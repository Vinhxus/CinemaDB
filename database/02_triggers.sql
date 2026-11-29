-- =====================================================================
-- 02_triggers.sql  —  Trigger kiểm tra ràng buộc ngữ nghĩa + trigger mục 2.2
-- Chạy sau 01_schema.sql.
-- Chỉ dùng trigger cho ràng buộc KHÔNG viết được bằng CHECK/FK/UNIQUE
-- (ràng buộc so sánh nhiều bảng, hoặc phụ thuộc thời điểm hiện tại).
-- Mọi lỗi dùng SIGNAL SQLSTATE '45000' với thông báo cụ thể.
-- =====================================================================
USE cinema;

DELIMITER $$

-- =====================================================================
-- MODULE 1: USER  (Vinh)  —  RB1, RB3, RB5, RB6
-- =====================================================================

-- RB1 (chuyên biệt hóa rời nhau): chỉ User có UserType='Client' mới có dòng trong Client
DROP TRIGGER IF EXISTS trg_client_bi $$
CREATE TRIGGER trg_client_bi BEFORE INSERT ON Client
FOR EACH ROW
BEGIN
    IF (SELECT UserType FROM Users WHERE UserID = NEW.UserID) <> 'Client' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tài khoản này có UserType khác Client, không thể thêm vào bảng Client';
    END IF;
END $$

-- Kiểm tra chung cho Staff khi INSERT/UPDATE: RB1, RB3, RB5, RB6
DROP TRIGGER IF EXISTS trg_staff_bi $$
CREATE TRIGGER trg_staff_bi BEFORE INSERT ON Staff
FOR EACH ROW
BEGIN
    DECLARE v_type VARCHAR(10);
    DECLARE v_birth DATE;
    DECLARE v_sup_pos VARCHAR(10);
    DECLARE v_sup_status VARCHAR(10);
    DECLARE v_sup_cinema INT;

    SELECT UserType, BirthDate INTO v_type, v_birth FROM Users WHERE UserID = NEW.UserID;

    -- RB1: rời nhau
    IF v_type <> 'Staff' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tài khoản này có UserType khác Staff, không thể thêm vào bảng Staff';
    END IF;

    -- RB3: đủ 18 tuổi tính đến StartDate
    IF TIMESTAMPDIFF(YEAR, v_birth, NEW.StartDate) < 18 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nhân viên phải đủ 18 tuổi tính đến ngày bắt đầu làm việc';
    END IF;

    IF NEW.SupervisorID IS NOT NULL THEN
        SELECT Position, Status, CinemaID INTO v_sup_pos, v_sup_status, v_sup_cinema
        FROM Staff WHERE UserID = NEW.SupervisorID;
        -- RB1: người quản lý phải là Manager
        IF v_sup_pos <> 'Manager' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Người quản lý được chọn không phải là Manager';
        END IF;
        -- RB5: không gán người quản lý đã nghỉ việc / bị đình chỉ
        IF v_sup_status <> 'Active' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Người quản lý được chọn đang không ở trạng thái Active';
        END IF;
        -- RB6: cùng rạp
        IF v_sup_cinema <> NEW.CinemaID THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nhân viên và người quản lý phải làm việc cùng một rạp';
        END IF;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_staff_bu $$
CREATE TRIGGER trg_staff_bu BEFORE UPDATE ON Staff
FOR EACH ROW
BEGIN
    DECLARE v_birth DATE;
    DECLARE v_sup_pos VARCHAR(10);
    DECLARE v_sup_status VARCHAR(10);
    DECLARE v_sup_cinema INT;
    DECLARE v_sub_count INT;

    -- RB3
    IF NEW.StartDate <> OLD.StartDate THEN
        SELECT BirthDate INTO v_birth FROM Users WHERE UserID = NEW.UserID;
        IF TIMESTAMPDIFF(YEAR, v_birth, NEW.StartDate) < 18 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nhân viên phải đủ 18 tuổi tính đến ngày bắt đầu làm việc';
        END IF;
    END IF;

    -- RB1, RB5, RB6 cho người quản lý mới
    IF NEW.SupervisorID IS NOT NULL AND
       (NOT (NEW.SupervisorID <=> OLD.SupervisorID) OR NEW.CinemaID <> OLD.CinemaID) THEN
        SELECT Position, Status, CinemaID INTO v_sup_pos, v_sup_status, v_sup_cinema
        FROM Staff WHERE UserID = NEW.SupervisorID;
        IF v_sup_pos <> 'Manager' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Người quản lý được chọn không phải là Manager';
        END IF;
        IF v_sup_status <> 'Active' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Người quản lý được chọn đang không ở trạng thái Active';
        END IF;
        IF v_sup_cinema <> NEW.CinemaID THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nhân viên và người quản lý phải làm việc cùng một rạp';
        END IF;
    END IF;

    -- Các thay đổi trên một Manager đang có nhân viên dưới quyền (chưa nghỉ)
    IF OLD.Position = 'Manager' THEN
        SELECT COUNT(*) INTO v_sub_count FROM Staff
        WHERE SupervisorID = OLD.UserID AND Status <> 'Resigned';
        IF v_sub_count > 0 THEN
            IF NEW.Position <> 'Manager' THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Manager còn nhân viên dưới quyền, không thể đổi chức vụ';
            END IF;
            -- RB5: phải chuyển nhân viên dưới quyền sang manager khác trước khi nghỉ / bị đình chỉ
            IF NEW.Status <> 'Active' AND OLD.Status = 'Active' THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Manager còn nhân viên dưới quyền, cần chuyển họ sang manager khác trước';
            END IF;
            -- RB6
            IF NEW.CinemaID <> OLD.CinemaID THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Manager còn nhân viên dưới quyền, không thể chuyển sang rạp khác';
            END IF;
        END IF;
    END IF;
END $$

-- RB3 khi sửa BirthDate trong Users; RB1: không cho đổi UserType
DROP TRIGGER IF EXISTS trg_users_bu $$
CREATE TRIGGER trg_users_bu BEFORE UPDATE ON Users
FOR EACH ROW
BEGIN
    DECLARE v_start DATE;
    IF NEW.UserType <> OLD.UserType THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Không được đổi loại tài khoản (Client/Staff)';
    END IF;
    IF NEW.BirthDate <> OLD.BirthDate AND OLD.UserType = 'Staff' THEN
        SELECT StartDate INTO v_start FROM Staff WHERE UserID = NEW.UserID;
        IF v_start IS NOT NULL AND TIMESTAMPDIFF(YEAR, NEW.BirthDate, v_start) < 18 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nhân viên phải đủ 18 tuổi tính đến ngày bắt đầu làm việc';
        END IF;
    END IF;
END $$

-- RB5: nhân viên không Active không được ghi nhận là người bán vé mới
DROP TRIGGER IF EXISTS trg_booking_staff_active $$
CREATE TRIGGER trg_booking_staff_active BEFORE INSERT ON Booking
FOR EACH ROW
BEGIN
    IF NEW.StaffID IS NOT NULL AND
       (SELECT Status FROM Staff WHERE UserID = NEW.StaffID) <> 'Active' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nhân viên bán vé đang không ở trạng thái Active';
    END IF;
END $$

DELIMITER ;

-- =====================================================================
-- MODULE 2: CINEMA AND MOVIE  (Ca)
-- =====================================================================

DELIMITER $$

DROP TRIGGER IF EXISTS trg_actor_bi $$
CREATE TRIGGER trg_actor_bi BEFORE INSERT ON Actor
FOR EACH ROW
BEGIN
    IF NEW.DateOfBirth > CURDATE() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Actor date of birth cannot be in the future';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_actor_bu $$
CREATE TRIGGER trg_actor_bu BEFORE UPDATE ON Actor
FOR EACH ROW
BEGIN
    IF NEW.DateOfBirth > CURDATE() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Actor date of birth cannot be in the future';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_screening_room_bi $$
CREATE TRIGGER trg_screening_room_bi BEFORE INSERT ON ScreeningRoom
FOR EACH ROW
BEGIN
    IF NEW.Capacity <> 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A new screening room must have zero capacity';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_screening_room_bu $$
CREATE TRIGGER trg_screening_room_bu BEFORE UPDATE ON ScreeningRoom
FOR EACH ROW
BEGIN
    DECLARE seat_count BIGINT;

    IF NEW.Capacity <> OLD.Capacity THEN
        SELECT COUNT(*) INTO seat_count
        FROM Seat
        WHERE CinemaID = NEW.CinemaID AND RoomNumber = NEW.RoomNumber
        FOR SHARE;

        IF NEW.Capacity <> seat_count THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Room capacity must equal its seat count';
        END IF;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_seat_ai $$
CREATE TRIGGER trg_seat_ai AFTER INSERT ON Seat
FOR EACH ROW
BEGIN
    UPDATE ScreeningRoom
    SET Capacity = Capacity + 1
    WHERE CinemaID = NEW.CinemaID AND RoomNumber = NEW.RoomNumber;
END $$

DROP TRIGGER IF EXISTS trg_seat_ad $$
CREATE TRIGGER trg_seat_ad AFTER DELETE ON Seat
FOR EACH ROW
BEGIN
    UPDATE ScreeningRoom
    SET Capacity = Capacity - 1
    WHERE CinemaID = OLD.CinemaID AND RoomNumber = OLD.RoomNumber;
END $$

DROP TRIGGER IF EXISTS trg_seat_au $$
CREATE TRIGGER trg_seat_au AFTER UPDATE ON Seat
FOR EACH ROW
BEGIN
    IF NEW.CinemaID <> OLD.CinemaID OR NEW.RoomNumber <> OLD.RoomNumber THEN
        UPDATE ScreeningRoom
        SET Capacity = Capacity - 1
        WHERE CinemaID = OLD.CinemaID AND RoomNumber = OLD.RoomNumber;

        UPDATE ScreeningRoom
        SET Capacity = Capacity + 1
        WHERE CinemaID = NEW.CinemaID AND RoomNumber = NEW.RoomNumber;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_screening_bi $$
CREATE TRIGGER trg_screening_bi BEFORE INSERT ON Screening
FOR EACH ROW
BEGIN
    CALL validate_screening_schedule(
        NEW.CinemaID, NEW.RoomNumber, NEW.ScreenDate, NEW.StartTime, NEW.MovieID,
        NULL, NULL, NULL, NULL
    );
END $$

DROP TRIGGER IF EXISTS trg_screening_bu $$
CREATE TRIGGER trg_screening_bu BEFORE UPDATE ON Screening
FOR EACH ROW
BEGIN
    IF NEW.CinemaID <> OLD.CinemaID OR NEW.RoomNumber <> OLD.RoomNumber
       OR NEW.ScreenDate <> OLD.ScreenDate OR NEW.StartTime <> OLD.StartTime
       OR NEW.MovieID <> OLD.MovieID THEN
        CALL validate_screening_schedule(
            NEW.CinemaID, NEW.RoomNumber, NEW.ScreenDate, NEW.StartTime, NEW.MovieID,
            OLD.CinemaID, OLD.RoomNumber, OLD.ScreenDate, OLD.StartTime
        );
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_movie_bu $$
CREATE TRIGGER trg_movie_bu BEFORE UPDATE ON Movie
FOR EACH ROW
BEGIN
    DECLARE locked_screening_count BIGINT;

    IF NEW.ReleaseDate <> OLD.ReleaseDate OR NEW.Duration <> OLD.Duration THEN
        SELECT COUNT(*) INTO locked_screening_count
        FROM Screening AS s
        STRAIGHT_JOIN ScreeningRoom AS r
            ON r.CinemaID = s.CinemaID AND r.RoomNumber = s.RoomNumber
        WHERE s.MovieID = OLD.MovieID
        FOR UPDATE OF r FOR SHARE OF s;
    END IF;

    IF NEW.ReleaseDate <> OLD.ReleaseDate AND EXISTS (
        SELECT 1
        FROM Screening AS s
        WHERE s.MovieID = OLD.MovieID AND s.ScreenDate < NEW.ReleaseDate
        FOR SHARE
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Movie release date would invalidate an existing screening';
    END IF;

    IF NEW.Duration <> OLD.Duration AND EXISTS (
        SELECT 1
        FROM Screening AS s
        JOIN Screening AS other
            ON other.CinemaID = s.CinemaID AND other.RoomNumber = s.RoomNumber
        JOIN Movie AS m ON m.MovieID = other.MovieID
        WHERE s.MovieID = OLD.MovieID
          AND (s.ScreenDate <> other.ScreenDate OR s.StartTime <> other.StartTime)
          AND TIMESTAMP(other.ScreenDate, other.StartTime) <
              DATE_ADD(TIMESTAMP(s.ScreenDate, s.StartTime), INTERVAL NEW.Duration MINUTE)
          AND TIMESTAMP(s.ScreenDate, s.StartTime) <
              DATE_ADD(
                  TIMESTAMP(other.ScreenDate, other.StartTime),
                  INTERVAL (CASE WHEN other.MovieID = OLD.MovieID THEN NEW.Duration ELSE m.Duration END) MINUTE
              )
        FOR SHARE
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Movie duration would cause existing screenings to overlap';
    END IF;
END $$

DELIMITER ;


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


-- =====================================================================
-- MODULE 4: COMBO AND FEEDBACK  (Tài)
-- TODO(Tài):
--   * RB1: FoodCombo.DiscountPrice <= Product.Price
--   * RB3: combo chỉ dùng khi BookingTime nằm trong [StartDate, EndDate]
--   * RB4: ProductType khớp bảng con; ReviewType khớp bảng con
--   * RB5: booking dùng TicketCombo phải có đúng SeatCount vé, đúng SeatType, đúng Format
--   * RB6: chỉ được review sau khi đã mua (booking Paid, đúng client...)
--   * RB7: mỗi client 1 review cho 1 phim, 1 service review cho 1 booking
-- =====================================================================
