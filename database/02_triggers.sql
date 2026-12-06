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
CREATE FUNCTION fn_CalcBookingTotal(p_BookingID INT, p_PromotionID INT)
RETURNS DECIMAL(12,0)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_combo_seats    INT DEFAULT 0;
    DECLARE v_ticket_amount  DECIMAL(14,2) DEFAULT 0;
    DECLARE v_product_amount DECIMAL(14,2) DEFAULT 0;
    DECLARE v_subtotal       DECIMAL(14,2) DEFAULT 0;
    DECLARE v_discount       DECIMAL(14,2) DEFAULT 0;
    DECLARE v_total          DECIMAL(14,2) DEFAULT 0;
    DECLARE v_type           VARCHAR(10);
    DECLARE v_value          DECIMAL(12,2);

    SELECT COALESCE(SUM(oi.Quantity * c.TicketCount), 0) INTO v_combo_seats
    FROM OrderItem oi
    JOIN Combo c ON c.ProductID = oi.ProductID
    WHERE oi.BookingID = p_BookingID;

    SELECT COALESCE(SUM(t.Price), 0) INTO v_ticket_amount
    FROM Ticket t
    WHERE t.BookingID = p_BookingID
      AND t.Status IN ('Valid','CheckedIn')
      AND (SELECT COUNT(*) FROM Ticket t2
           WHERE t2.BookingID = p_BookingID
             AND t2.Status IN ('Valid','CheckedIn')
             AND t2.TicketNo < t.TicketNo) >= v_combo_seats;

    SELECT COALESCE(SUM(Quantity * UnitPrice), 0) INTO v_product_amount
    FROM OrderItem
    WHERE BookingID = p_BookingID;

    SET v_subtotal = v_ticket_amount + v_product_amount;

    IF p_PromotionID IS NOT NULL THEN
        SELECT DiscountType, DiscountValue INTO v_type, v_value
        FROM Promotion WHERE PromotionID = p_PromotionID;

        IF v_type = 'Percentage' THEN
            SET v_discount = v_subtotal * v_value / 100;
        ELSE
            SET v_discount = v_value;
        END IF;
    END IF;

    SET v_total = GREATEST(v_subtotal - v_discount, 0);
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
    IF NEW.PromotionID IS NOT NULL AND NOT (NEW.PromotionID <=> OLD.PromotionID) THEN
        CALL sp_CheckPromotion(NEW.PromotionID, NEW.BookingTime, NEW.BookingID);
    END IF;

    SET NEW.TotalAmount = fn_CalcBookingTotal(NEW.BookingID, NEW.PromotionID);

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
    IF NOT (NEW.EarnedPoints <=> OLD.EarnedPoints) THEN
        UPDATE Client
           SET RewardPoints = RewardPoints + COALESCE(NEW.EarnedPoints, 0) - COALESCE(OLD.EarnedPoints, 0)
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

    IF (NEW.CinemaID <> OLD.CinemaID OR NEW.RoomNumber <> OLD.RoomNumber
        OR NEW.SeatRow <> OLD.SeatRow OR NEW.SeatNumber <> OLD.SeatNumber
        OR NEW.ScreenDate <> OLD.ScreenDate OR NEW.StartTime <> OLD.StartTime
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
            SET v_msg = CONCAT('This ticket was paid through ', v_partner,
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
       SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID)
     WHERE BookingID = NEW.BookingID;
END $$

DROP TRIGGER IF EXISTS trg_ticket_au $$
CREATE TRIGGER trg_ticket_au AFTER UPDATE ON Ticket
FOR EACH ROW
BEGIN
    IF NEW.Price <> OLD.Price OR NEW.Status <> OLD.Status THEN
        UPDATE Booking
           SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID)
         WHERE BookingID = NEW.BookingID;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_ticket_ad $$
CREATE TRIGGER trg_ticket_ad AFTER DELETE ON Ticket
FOR EACH ROW
BEGIN
    UPDATE Booking
       SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID)
     WHERE BookingID = OLD.BookingID;
END $$

DROP TRIGGER IF EXISTS trg_orderitem_ai $$
CREATE TRIGGER trg_orderitem_ai AFTER INSERT ON OrderItem
FOR EACH ROW
BEGIN
    UPDATE Booking
       SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID)
     WHERE BookingID = NEW.BookingID;
END $$

DROP TRIGGER IF EXISTS trg_orderitem_au $$
CREATE TRIGGER trg_orderitem_au AFTER UPDATE ON OrderItem
FOR EACH ROW
BEGIN
    UPDATE Booking
       SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID)
     WHERE BookingID IN (OLD.BookingID, NEW.BookingID);
END $$

DROP TRIGGER IF EXISTS trg_orderitem_ad $$
CREATE TRIGGER trg_orderitem_ad AFTER DELETE ON OrderItem
FOR EACH ROW
BEGIN
    UPDATE Booking
       SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID)
     WHERE BookingID = OLD.BookingID;
END $$

DROP TRIGGER IF EXISTS trg_payment_au $$
CREATE TRIGGER trg_payment_au AFTER UPDATE ON Payment
FOR EACH ROW
BEGIN
    IF NEW.Status = 'Success' AND OLD.Status <> 'Success' THEN
        UPDATE Booking
           SET TotalAmount = fn_CalcBookingTotal(BookingID, PromotionID)
         WHERE BookingID = NEW.BookingID;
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

DELIMITER $$

DROP TRIGGER IF EXISTS trg_combo_bi $$
CREATE TRIGGER trg_combo_bi BEFORE INSERT ON Combo
FOR EACH ROW
BEGIN
    DECLARE v_price DECIMAL(12,0);
    DECLARE v_type  VARCHAR(10);

    SELECT Price, ProductType INTO v_price, v_type
    FROM Product WHERE ProductID = NEW.ProductID;

    IF v_type <> 'Combo' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ProductType phải là Combo mới được thêm vào bảng Combo';
    END IF;
    IF NEW.DiscountPrice > v_price THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Giá khuyến mãi (DiscountPrice) không được lớn hơn giá gốc (Price)';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_combo_bu $$
CREATE TRIGGER trg_combo_bu BEFORE UPDATE ON Combo
FOR EACH ROW
BEGIN
    DECLARE v_price DECIMAL(12,0);
    SELECT Price INTO v_price FROM Product WHERE ProductID = NEW.ProductID;

    IF NEW.DiscountPrice > v_price THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Giá khuyến mãi (DiscountPrice) không được lớn hơn giá gốc (Price)';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_singleitem_bi $$
CREATE TRIGGER trg_singleitem_bi BEFORE INSERT ON SingleItem
FOR EACH ROW
BEGIN
    IF (SELECT ProductType FROM Product WHERE ProductID = NEW.ProductID) <> 'SingleItem' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ProductType phải là SingleItem mới được thêm vào bảng SingleItem';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_combodetail_bd $$
CREATE TRIGGER trg_combodetail_bd BEFORE DELETE ON ComboDetail
FOR EACH ROW
BEGIN
    IF (SELECT COUNT(*) FROM ComboDetail WHERE ComboID = OLD.ComboID) <= 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Combo bắt buộc phải có ít nhất 1 món ăn/nước kèm theo';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_orderitem_check_combo_bi $$
CREATE TRIGGER trg_orderitem_check_combo_bi BEFORE INSERT ON OrderItem
FOR EACH ROW
BEGIN
    DECLARE v_start DATE;
    DECLARE v_end   DATE;
    DECLARE v_btime DATETIME;

    SELECT StartDate, EndDate INTO v_start, v_end
    FROM Combo WHERE ProductID = NEW.ProductID;

    IF v_start IS NOT NULL THEN
        SELECT BookingTime INTO v_btime FROM Booking WHERE BookingID = NEW.BookingID;
        IF DATE(v_btime) < v_start OR DATE(v_btime) > v_end THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Combo đã hết hạn hoặc chưa tới ngày áp dụng tại thời điểm đặt';
        END IF;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_booking_check_combo_bu $$
CREATE TRIGGER trg_booking_check_combo_bu BEFORE UPDATE ON Booking
FOR EACH ROW
BEGIN
    DECLARE v_check VARCHAR(255);
    IF NEW.Status = 'Paid' AND OLD.Status <> 'Paid' THEN
        SET v_check = fn_CheckCombo(NEW.BookingID);
        IF v_check <> 'OK' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_check;
        END IF;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_moviereview_bi $$
CREATE TRIGGER trg_moviereview_bi BEFORE INSERT ON MovieReview
FOR EACH ROW
BEGIN
    DECLARE v_type    VARCHAR(10);
    DECLARE v_client  INT;
    DECLARE v_booking INT;
    DECLARE v_bclient INT;
    DECLARE v_bstatus VARCHAR(10);

    SELECT ReviewType, ClientID, BookingID INTO v_type, v_client, v_booking
    FROM Review WHERE ReviewID = NEW.ReviewID;

    IF v_type <> 'Movie' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ReviewType must be Movie to add to MovieReview';
    END IF;

    SELECT ClientID, Status INTO v_bclient, v_bstatus
    FROM Booking WHERE BookingID = v_booking;

    IF v_bclient <> v_client OR v_bstatus <> 'Paid' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Movie revieew can only be made after payment';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM Ticket t
        JOIN Screening s ON s.CinemaID = t.CinemaID AND s.RoomNumber = t.RoomNumber
                        AND s.ScreenDate = t.ScreenDate AND s.StartTime = t.StartTime
        WHERE t.BookingID = v_booking
          AND s.MovieID = NEW.MovieID
          AND t.Status IN ('Valid', 'CheckedIn')
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Booking mismatch the movie';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM MovieReview mr
        JOIN Review r ON r.ReviewID = mr.ReviewID
        WHERE r.ClientID = v_client AND mr.MovieID = NEW.MovieID
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'review already exists';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_servicereview_bi $$
CREATE TRIGGER trg_servicereview_bi BEFORE INSERT ON ServiceReview
FOR EACH ROW
BEGIN
    DECLARE v_type    VARCHAR(10);
    DECLARE v_client  INT;
    DECLARE v_booking INT;
    DECLARE v_bclient INT;
    DECLARE v_bstatus VARCHAR(10);

    SELECT ReviewType, ClientID, BookingID INTO v_type, v_client, v_booking
    FROM Review WHERE ReviewID = NEW.ReviewID;

    IF v_type <> 'Service' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ReviewType must be Service to add to ServiceReview';
    END IF;

    SELECT ClientID, Status INTO v_bclient, v_bstatus
    FROM Booking WHERE BookingID = v_booking;

    IF v_bclient <> v_client OR v_bstatus <> 'Paid' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'review can only be made after payment';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM Ticket
        WHERE BookingID = v_booking AND CinemaID = NEW.CinemaID AND Status IN ('Valid', 'CheckedIn')
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Booking does not have ticket at this cinema';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM ServiceReview sr
        JOIN Review r ON r.ReviewID = sr.ReviewID
        WHERE r.BookingID = v_booking
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Booking already has a review';
    END IF;
END $$

DELIMITER ;
