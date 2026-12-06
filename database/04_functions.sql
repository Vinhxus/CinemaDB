-- =====================================================================
-- 04_functions.sql  —  Mục 2.4: hai hàm
-- Mỗi hàm phải có: IF và/hoặc LOOP, CURSOR, câu truy vấn lấy dữ liệu để
-- kiểm tra/tính toán, tham số đầu vào và kiểm tra tham số đầu vào.
-- Chạy sau 03_procedures.sql.
-- Lưu ý MySQL: nếu bật binary log, cần chạy lệnh dưới (hoặc khai báo READS SQL DATA).
-- =====================================================================
USE cinema;
SET GLOBAL log_bin_trust_function_creators = 1;

-- F1 (Ca): Tỷ lệ lấp đầy / số ghế trống của một phòng (hoặc một suất chiếu), dùng cursor.
DELIMITER $$

DROP FUNCTION IF EXISTS fn_RoomOccupancyRate $$
CREATE FUNCTION fn_RoomOccupancyRate(p_CinemaID INT, p_RoomNumber INT, p_Date DATE)
RETURNS DECIMAL(5,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE room_capacity INT;
    DECLARE screening_start TIME;
    DECLARE occupied_seats BIGINT;
    DECLARE total_occupied_seats BIGINT DEFAULT 0;
    DECLARE total_seats BIGINT DEFAULT 0;
    DECLARE done BOOLEAN DEFAULT FALSE;

    DECLARE screening_cursor CURSOR FOR
        SELECT s.StartTime
        FROM Screening AS s
        WHERE s.CinemaID = p_CinemaID
          AND s.RoomNumber = p_RoomNumber
          AND s.ScreenDate = p_Date;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    IF p_CinemaID IS NULL OR p_CinemaID <= 0
       OR p_RoomNumber IS NULL OR p_RoomNumber <= 0
       OR p_Date IS NULL OR YEAR(p_Date) = 0 OR MONTH(p_Date) = 0 OR DAY(p_Date) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cinema ID, room number, and screening date must be valid';
    END IF;

    SET room_capacity = (
        SELECT r.Capacity
        FROM ScreeningRoom AS r
        WHERE r.CinemaID = p_CinemaID AND r.RoomNumber = p_RoomNumber
    );

    IF room_capacity IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Screening room does not exist';
    END IF;

    OPEN screening_cursor;

    screening_loop: LOOP
        FETCH screening_cursor INTO screening_start;
        IF done THEN
            LEAVE screening_loop;
        END IF;

        SELECT COUNT(DISTINCT t.SeatRow, t.SeatNumber) INTO occupied_seats
        FROM Ticket AS t
        JOIN Booking AS b ON b.BookingID = t.BookingID
        WHERE t.CinemaID = p_CinemaID
          AND t.RoomNumber = p_RoomNumber
          AND t.ScreenDate = p_Date
          AND t.StartTime = screening_start
          AND t.Status IN ('Valid', 'CheckedIn')
          AND b.Status IN ('Holding', 'Paid');

        SET total_occupied_seats = total_occupied_seats + occupied_seats;
        SET total_seats = total_seats + room_capacity;
    END LOOP;

    CLOSE screening_cursor;

    IF total_seats = 0 THEN
        RETURN NULL;
    END IF;

    RETURN ROUND(total_occupied_seats * 100.00 / total_seats, 2);
END $$

DELIMITER ;


-- F2 (Tài): Kiểm tra TicketCombo của một booking (SeatCount, SeatType, Format), dùng cursor.
-- Dựa trên hàm của Tài, sửa cho khớp bảng TicketCombo / Ticket của nhóm.
-- Trả về 'OK' (hợp lệ hoặc booking không dùng combo) hoặc chuỗi mô tả lỗi.
DELIMITER $$

DROP FUNCTION IF EXISTS fn_CheckCombo $$
CREATE FUNCTION fn_CheckCombo(p_BookingID INT)
RETURNS VARCHAR(255)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_found          INT DEFAULT 0;
    DECLARE v_combo_id       INT;
    DECLARE v_combo_name     VARCHAR(100);
    DECLARE v_req_qty        INT;
    DECLARE v_req_seat       VARCHAR(10);
    DECLARE v_req_format     VARCHAR(5);
    DECLARE v_food_items     INT DEFAULT 0;
    DECLARE v_actual_match   INT DEFAULT 0;
    DECLARE v_total_req      INT DEFAULT 0;
    DECLARE v_total_tickets  INT DEFAULT 0;
    DECLARE v_done           BOOLEAN DEFAULT FALSE;

    DECLARE cur_combos CURSOR FOR
        SELECT c.ProductID, p.ProductName, (oi.Quantity * c.TicketCount) AS ReqTickets, c.SeatType, c.Format
        FROM OrderItem oi
        JOIN Product p ON p.ProductID = oi.ProductID
        JOIN Combo c   ON c.ProductID = oi.ProductID
        WHERE oi.BookingID = p_BookingID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

    IF p_BookingID IS NULL OR p_BookingID <= 0 THEN
        RETURN 'BookingID must be a positive interger';
    END IF;

    SELECT COUNT(*) INTO v_found FROM Booking WHERE BookingID = p_BookingID;
    IF v_found = 0 THEN
        RETURN 'Booking not exist';
    END IF;

    OPEN cur_combos;
    combo_loop: LOOP
        FETCH cur_combos INTO v_combo_id, v_combo_name, v_req_qty, v_req_seat, v_req_format;
        IF v_done THEN
            LEAVE combo_loop;
        END IF;

        SELECT COUNT(*) INTO v_food_items FROM ComboDetail WHERE ComboID = v_combo_id;
        IF v_food_items = 0 THEN
            CLOSE cur_combos;
            RETURN CONCAT('Configuration error', v_combo_name, ' food/drink has not been included yet');
        END IF;

        SET v_total_req = v_total_req + v_req_qty;

        SELECT COUNT(*) INTO v_actual_match
        FROM Ticket t
        JOIN Seat st      ON st.CinemaID = t.CinemaID AND st.RoomNumber = t.RoomNumber
                         AND st.SeatRow = t.SeatRow   AND st.SeatNumber = t.SeatNumber
        JOIN Screening sc ON sc.CinemaID = t.CinemaID     AND sc.RoomNumber = t.RoomNumber
                         AND sc.ScreenDate = t.ScreenDate AND sc.StartTime = t.StartTime
        WHERE t.BookingID = p_BookingID
          AND t.Status IN ('Valid', 'CheckedIn')
          AND st.SeatType = v_req_seat
          AND sc.Format   = v_req_format;

        IF v_actual_match < v_req_qty THEN
            CLOSE cur_combos;
            RETURN CONCAT('not enough ticket ', v_combo_name, ': require ', v_req_qty,
                          ' ticket ', v_req_format, ' ', v_req_seat, ', has ', v_actual_match);
        END IF;
    END LOOP;
    CLOSE cur_combos;

    SELECT COUNT(*) INTO v_total_tickets
    FROM Ticket
    WHERE BookingID = p_BookingID AND Status IN ('Valid', 'CheckedIn');

    IF v_total_tickets < v_total_req THEN
        RETURN CONCAT('not enough ticket: does not meet the combo requirement ', v_total_req,
                      ' ticket, booking has ', v_total_tickets, ' ticket');
    END IF;

    RETURN 'OK';
END $$

DELIMITER ;