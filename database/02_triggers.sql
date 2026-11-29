DELIMITER $$

DROP FUNCTION IF EXISTS fn_CalcBookingTotal $$
CREATE FUNCTION fn_CalcBookingTotal(p_BookingID INT, p_PromotionID INT, p_TicketComboID INT)
RETURNS DECIMAL(12,0)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_ticket_count   INT DEFAULT 0;
    DECLARE v_seat_count     INT DEFAULT 0;
    DECLARE v_combo_price    DECIMAL(12,0) DEFAULT 0;
    DECLARE v_extra_amount   DECIMAL(14,2) DEFAULT 0;
    DECLARE v_ticket_amount  DECIMAL(14,2) DEFAULT 0;
    DECLARE v_product_amount DECIMAL(14,2) DEFAULT 0;
    DECLARE v_subtotal       DECIMAL(14,2) DEFAULT 0;
    DECLARE v_discount       DECIMAL(14,2) DEFAULT 0;
    DECLARE v_total          DECIMAL(14,2) DEFAULT 0;
    DECLARE v_type           VARCHAR(10);
    DECLARE v_value          DECIMAL(12,2);

    IF p_TicketComboID IS NULL THEN
        SELECT COALESCE(SUM(Price), 0) INTO v_ticket_amount
        FROM Ticket
        WHERE BookingID = p_BookingID AND Status IN ('Valid','CheckedIn');
    ELSE
        SELECT COUNT(*) INTO v_ticket_count
        FROM Ticket
        WHERE BookingID = p_BookingID AND Status IN ('Valid','CheckedIn');

        IF v_ticket_count > 0 THEN
            SELECT SeatCount, ComboPrice INTO v_seat_count, v_combo_price
            FROM TicketCombo
            WHERE TicketComboID = p_TicketComboID;

            SELECT COALESCE(SUM(t.Price), 0) INTO v_extra_amount
            FROM Ticket t
            WHERE t.BookingID = p_BookingID
              AND t.Status IN ('Valid','CheckedIn')
              AND (SELECT COUNT(*) FROM Ticket t2
                   WHERE t2.BookingID = p_BookingID
                     AND t2.Status IN ('Valid','CheckedIn')
                     AND t2.TicketNo < t.TicketNo) >= v_seat_count;

            SET v_ticket_amount = v_combo_price + v_extra_amount;
        END IF;
    END IF;

    SELECT COALESCE(SUM(Quantity * UnitPrice), 0) INTO v_product_amount
    FROM OrderItem
    WHERE BookingID = p_BookingID;

    SET v_subtotal = v_ticket_amount + v_product_amount;

    IF p_PromotionID IS NOT NULL THEN
        SELECT DiscountType, DiscountValue INTO v_type, v_value
        FROM Promotion
        WHERE PromotionID = p_PromotionID;

        IF v_type = 'Percentage' THEN
            SET v_discount = v_subtotal * v_value / 100;
        ELSE
            SET v_discount = v_value;
        END IF;
    END IF;

    SET v_total = v_subtotal - v_discount;
    IF v_total < 0 THEN
        SET v_total = 0;
    END IF;

    RETURN ROUND(v_total, 0);
END $$

DROP PROCEDURE IF EXISTS sp_CheckPromotion $$
CREATE PROCEDURE sp_CheckPromotion(IN p_PromotionID INT, IN p_BookingTime DATETIME, IN p_BookingID INT)
BEGIN
    DECLARE v_code  VARCHAR(20);
    DECLARE v_start DATE;
    DECLARE v_end   DATE;
    DECLARE v_limit INT;
    DECLARE v_used  INT;
    DECLARE v_msg   VARCHAR(255);

    SELECT PromoCode, StartDate, EndDate, UsageLimit INTO v_code, v_start, v_end, v_limit
    FROM Promotion
    WHERE PromotionID = p_PromotionID;

    IF DATE(p_BookingTime) < v_start OR DATE(p_BookingTime) > v_end THEN
        SET v_msg = CONCAT('Promotion ', v_code, ' is only valid from ', v_start, ' to ', v_end,
                           ', the booking time is ', p_BookingTime);
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    SELECT COUNT(*) INTO v_used
    FROM Booking
    WHERE PromotionID = p_PromotionID
      AND (p_BookingID IS NULL OR BookingID <> p_BookingID);

    IF v_used >= v_limit THEN
        SET v_msg = CONCAT('Promotion ', v_code, ' has reached its usage limit of ', v_limit, ' bookings');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;
END $$

DROP PROCEDURE IF EXISTS sp_ExpireHoldingBookings $$
CREATE PROCEDURE sp_ExpireHoldingBookings()
BEGIN
    UPDATE Booking b
       SET b.Status = 'Expired'
     WHERE b.Status = 'Holding'
       AND DATE_ADD(b.BookingTime, INTERVAL 10 MINUTE) < NOW()
       AND NOT EXISTS (SELECT 1 FROM Payment p
                       WHERE p.BookingID = b.BookingID AND p.Status = 'Success');
    SELECT ROW_COUNT() AS ExpiredBookings;
END $$

DROP TRIGGER IF EXISTS trg_promotion_bu $$
CREATE TRIGGER trg_promotion_bu BEFORE UPDATE ON Promotion
FOR EACH ROW
BEGIN
    DECLARE v_used INT;
    DECLARE v_msg  VARCHAR(255);

    IF NEW.StartDate <> OLD.StartDate OR NEW.EndDate <> OLD.EndDate THEN
        IF EXISTS (SELECT 1 FROM Booking
                   WHERE PromotionID = OLD.PromotionID
                     AND (DATE(BookingTime) < NEW.StartDate OR DATE(BookingTime) > NEW.EndDate)) THEN
            SET v_msg = CONCAT('New dates of promotion ', OLD.PromoCode,
                               ' would leave existing bookings outside the valid period');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
    END IF;

    IF NEW.UsageLimit <> OLD.UsageLimit THEN
        SELECT COUNT(*) INTO v_used FROM Booking WHERE PromotionID = OLD.PromotionID;
        IF NEW.UsageLimit < v_used THEN
            SET v_msg = CONCAT('Usage limit of promotion ', OLD.PromoCode,
                               ' cannot be lower than the ', v_used, ' bookings that already use it');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_promotion_au $$
CREATE TRIGGER trg_promotion_au AFTER UPDATE ON Promotion
FOR EACH ROW
BEGIN
    IF NEW.DiscountType <> OLD.DiscountType OR NEW.DiscountValue <> OLD.DiscountValue THEN
        UPDATE Booking
           SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID, TicketComboID)
         WHERE PromotionID = NEW.PromotionID;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_booking_bi $$
CREATE TRIGGER trg_booking_bi BEFORE INSERT ON Booking
FOR EACH ROW
BEGIN
    IF NEW.PromotionID IS NOT NULL THEN
        CALL sp_CheckPromotion(NEW.PromotionID, NEW.BookingTime, NULL);
    END IF;

    SET NEW.TotalAmount  = 0;
    SET NEW.EarnedPoints = NULL;
END $$

DROP TRIGGER IF EXISTS trg_booking_bu $$
CREATE TRIGGER trg_booking_bu BEFORE UPDATE ON Booking
FOR EACH ROW
BEGIN
    DECLARE v_msg VARCHAR(255);

    IF NEW.PromotionID IS NOT NULL AND
       (NOT (NEW.PromotionID <=> OLD.PromotionID) OR NEW.BookingTime <> OLD.BookingTime) THEN
        CALL sp_CheckPromotion(NEW.PromotionID, NEW.BookingTime, NEW.BookingID);
    END IF;

    IF NEW.BookingTime <> OLD.BookingTime AND EXISTS (
        SELECT 1 FROM Payment
        WHERE BookingID = NEW.BookingID AND Status = 'Success'
          AND PaymentTime > DATE_ADD(NEW.BookingTime, INTERVAL 10 MINUTE)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'New booking time would put the successful payment after the 10-minute holding time';
    END IF;

    IF OLD.Status = 'Expired' AND NEW.Status <> 'Expired' AND EXISTS (
        SELECT 1
        FROM Ticket t
        JOIN Ticket o   ON  o.CinemaID   = t.CinemaID   AND o.RoomNumber = t.RoomNumber
                        AND o.SeatRow    = t.SeatRow    AND o.SeatNumber = t.SeatNumber
                        AND o.ScreenDate = t.ScreenDate AND o.StartTime  = t.StartTime
                        AND o.BookingID <> t.BookingID
        JOIN Booking ob ON ob.BookingID = o.BookingID
        WHERE t.BookingID = NEW.BookingID
          AND t.Status <> 'Cancelled'
          AND o.Status <> 'Cancelled'
          AND ob.Status <> 'Expired') THEN
        SET v_msg = CONCAT('Booking ', NEW.BookingID,
                           ' cannot leave Expired: one of its seats has been taken by another ticket');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    SET NEW.TotalAmount = fn_CalcBookingTotal(NEW.BookingID, NEW.PromotionID, NEW.TicketComboID);

    IF EXISTS (SELECT 1 FROM Payment WHERE BookingID = NEW.BookingID AND Status = 'Success') THEN
        SET NEW.EarnedPoints = FLOOR(NEW.TotalAmount / 10000);
    ELSE
        SET NEW.EarnedPoints = NULL;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_booking_au $$
CREATE TRIGGER trg_booking_au AFTER UPDATE ON Booking
FOR EACH ROW
BEGIN
    IF NEW.ClientID = OLD.ClientID THEN
        IF NOT (NEW.EarnedPoints <=> OLD.EarnedPoints) THEN
            UPDATE Client
               SET RewardPoints = RewardPoints + COALESCE(NEW.EarnedPoints, 0) - COALESCE(OLD.EarnedPoints, 0)
             WHERE UserID = NEW.ClientID;
        END IF;
    ELSE
        UPDATE Client SET RewardPoints = RewardPoints - COALESCE(OLD.EarnedPoints, 0)
         WHERE UserID = OLD.ClientID;
        UPDATE Client SET RewardPoints = RewardPoints + COALESCE(NEW.EarnedPoints, 0)
         WHERE UserID = NEW.ClientID;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_ticket_bi $$
CREATE TRIGGER trg_ticket_bi BEFORE INSERT ON Ticket
FOR EACH ROW
BEGIN
    DECLARE v_msg VARCHAR(255);

    IF TIMESTAMP(NEW.ScreenDate, NEW.StartTime) <= NOW() THEN
        SET v_msg = CONCAT('The screening at ', TIMESTAMP(NEW.ScreenDate, NEW.StartTime),
                           ' has already started, a ticket cannot be created');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    IF NEW.Status <> 'Cancelled'
       AND (SELECT Status FROM Booking WHERE BookingID = NEW.BookingID) <> 'Expired'
       AND EXISTS (
           SELECT 1
           FROM Ticket o JOIN Booking ob ON ob.BookingID = o.BookingID
           WHERE o.CinemaID   = NEW.CinemaID   AND o.RoomNumber = NEW.RoomNumber
             AND o.SeatRow    = NEW.SeatRow    AND o.SeatNumber = NEW.SeatNumber
             AND o.ScreenDate = NEW.ScreenDate AND o.StartTime  = NEW.StartTime
             AND o.Status <> 'Cancelled'
             AND ob.Status <> 'Expired') THEN
        SET v_msg = CONCAT('Seat ', NEW.SeatRow, NEW.SeatNumber, ' of room ', NEW.RoomNumber,
                           ' is already taken for the screening at ', TIMESTAMP(NEW.ScreenDate, NEW.StartTime));
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_ticket_bu $$
CREATE TRIGGER trg_ticket_bu BEFORE UPDATE ON Ticket
FOR EACH ROW
BEGIN
    DECLARE v_partner VARCHAR(30);
    DECLARE v_msg     VARCHAR(255);

    IF (NEW.ScreenDate <> OLD.ScreenDate OR NEW.StartTime <> OLD.StartTime
        OR NEW.CinemaID <> OLD.CinemaID OR NEW.RoomNumber <> OLD.RoomNumber)
       AND TIMESTAMP(NEW.ScreenDate, NEW.StartTime) <= NOW() THEN
        SET v_msg = CONCAT('The screening at ', TIMESTAMP(NEW.ScreenDate, NEW.StartTime),
                           ' has already started, the ticket cannot be moved to it');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    IF (NEW.CinemaID <> OLD.CinemaID OR NEW.RoomNumber <> OLD.RoomNumber
        OR NEW.SeatRow <> OLD.SeatRow OR NEW.SeatNumber <> OLD.SeatNumber
        OR NEW.ScreenDate <> OLD.ScreenDate OR NEW.StartTime <> OLD.StartTime
        OR NEW.BookingID <> OLD.BookingID
        OR (OLD.Status = 'Cancelled' AND NEW.Status <> 'Cancelled'))
       AND NEW.Status <> 'Cancelled'
       AND (SELECT Status FROM Booking WHERE BookingID = NEW.BookingID) <> 'Expired'
       AND EXISTS (
           SELECT 1
           FROM Ticket o JOIN Booking ob ON ob.BookingID = o.BookingID
           WHERE o.CinemaID   = NEW.CinemaID   AND o.RoomNumber = NEW.RoomNumber
             AND o.SeatRow    = NEW.SeatRow    AND o.SeatNumber = NEW.SeatNumber
             AND o.ScreenDate = NEW.ScreenDate AND o.StartTime  = NEW.StartTime
             AND NOT (o.BookingID = OLD.BookingID AND o.TicketNo = OLD.TicketNo)
             AND o.Status <> 'Cancelled'
             AND ob.Status <> 'Expired') THEN
        SET v_msg = CONCAT('Seat ', NEW.SeatRow, NEW.SeatNumber, ' of room ', NEW.RoomNumber,
                           ' is already taken for the screening at ', TIMESTAMP(NEW.ScreenDate, NEW.StartTime));
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    IF NEW.Status IN ('Cancelled','Exchanged') AND NEW.Status <> OLD.Status THEN
        SELECT MIN(Partner) INTO v_partner
        FROM Payment
        WHERE BookingID = OLD.BookingID AND Status = 'Success' AND Partner IS NOT NULL;

        IF v_partner IS NOT NULL THEN
            SET v_msg = CONCAT('This ticket was bought through ', v_partner,
                               ' and cannot be ', LOWER(NEW.Status));
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_ticket_ai $$
CREATE TRIGGER trg_ticket_ai AFTER INSERT ON Ticket
FOR EACH ROW
BEGIN
    UPDATE Booking
       SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID, TicketComboID)
     WHERE BookingID = NEW.BookingID;
END $$

DROP TRIGGER IF EXISTS trg_ticket_au $$
CREATE TRIGGER trg_ticket_au AFTER UPDATE ON Ticket
FOR EACH ROW
BEGIN
    IF NEW.Price <> OLD.Price OR NEW.Status <> OLD.Status OR NEW.TicketNo <> OLD.TicketNo
       OR NEW.BookingID <> OLD.BookingID THEN
        UPDATE Booking
           SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID, TicketComboID)
         WHERE BookingID IN (OLD.BookingID, NEW.BookingID);
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_ticket_ad $$
CREATE TRIGGER trg_ticket_ad AFTER DELETE ON Ticket
FOR EACH ROW
BEGIN
    UPDATE Booking
       SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID, TicketComboID)
     WHERE BookingID = OLD.BookingID;
END $$

DROP TRIGGER IF EXISTS trg_payment_bi $$
CREATE TRIGGER trg_payment_bi BEFORE INSERT ON Payment
FOR EACH ROW
BEGIN
    DECLARE v_time DATETIME;
    DECLARE v_msg  VARCHAR(255);

    IF NEW.Status = 'Success' THEN
        SELECT BookingTime INTO v_time FROM Booking WHERE BookingID = NEW.BookingID;
        IF NEW.PaymentTime > DATE_ADD(v_time, INTERVAL 10 MINUTE) THEN
            SET v_msg = CONCAT('The holding time of booking ', NEW.BookingID, ' ended at ',
                               DATE_ADD(v_time, INTERVAL 10 MINUTE), ', the payment cannot be successful');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_payment_bu $$
CREATE TRIGGER trg_payment_bu BEFORE UPDATE ON Payment
FOR EACH ROW
BEGIN
    DECLARE v_time DATETIME;
    DECLARE v_msg  VARCHAR(255);

    IF NEW.Status = 'Success' THEN
        SELECT BookingTime INTO v_time FROM Booking WHERE BookingID = NEW.BookingID;
        IF NEW.PaymentTime > DATE_ADD(v_time, INTERVAL 10 MINUTE) THEN
            SET v_msg = CONCAT('The holding time of booking ', NEW.BookingID, ' ended at ',
                               DATE_ADD(v_time, INTERVAL 10 MINUTE), ', the payment cannot be successful');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
        END IF;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_payment_ai $$
CREATE TRIGGER trg_payment_ai AFTER INSERT ON Payment
FOR EACH ROW
BEGIN
    IF NEW.Status = 'Success' THEN
        UPDATE Booking
           SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID, TicketComboID)
         WHERE BookingID = NEW.BookingID;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_payment_au $$
CREATE TRIGGER trg_payment_au AFTER UPDATE ON Payment
FOR EACH ROW
BEGIN
    IF NEW.Status <> OLD.Status OR NEW.BookingID <> OLD.BookingID THEN
        UPDATE Booking
           SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID, TicketComboID)
         WHERE BookingID IN (OLD.BookingID, NEW.BookingID);
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_payment_ad $$
CREATE TRIGGER trg_payment_ad AFTER DELETE ON Payment
FOR EACH ROW
BEGIN
    IF OLD.Status = 'Success' THEN
        UPDATE Booking
           SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID, TicketComboID)
         WHERE BookingID = OLD.BookingID;
    END IF;
END $$

DELIMITER ;
