-- 03_procedures.sql  —  Section 2.1 (insert/update/delete Staff) and 2.3 (2 query procedures)
-- Run after 02_triggers.sql.
USE cinema;

DELIMITER $$

-- 2.1  INSERT / UPDATE / DELETE PROCEDURES ON STAFF  (Vinh)
-- A staff member is 1 Users row + 1 Staff row, so each procedure
-- works on both tables in a single transaction.

DROP PROCEDURE IF EXISTS InsertStaff $$
CREATE PROCEDURE InsertStaff(
    IN p_Name          VARCHAR(100),
    IN p_BirthDate     DATE,
    IN p_Email         VARCHAR(100),
    IN p_Phone         VARCHAR(15),
    IN p_Password      VARCHAR(100),
    IN p_StartDate     DATE,
    IN p_Salary        DECIMAL(12,0),
    IN p_Position      VARCHAR(10),
    IN p_CinemaID      INT,
    IN p_SupervisorID  INT
)
BEGIN
    DECLARE v_sup_pos VARCHAR(10);
    DECLARE v_sup_status VARCHAR(10);
    DECLARE v_sup_cinema INT;
    DECLARE v_sup_salary DECIMAL(12,0);
    DECLARE v_new_id INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Required fields
    IF p_Name IS NULL OR TRIM(p_Name) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff full name cannot be empty';
    END IF;
    IF p_BirthDate IS NULL OR p_StartDate IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Birth date and start date cannot be empty';
    END IF;
    IF p_Password IS NULL OR CHAR_LENGTH(p_Password) < 6 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Password must be at least 6 characters';
    END IF;

    -- Email / Phone format and uniqueness (RB4)
    IF p_Email IS NULL OR p_Email NOT REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid email format (e.g. name@gmail.com)';
    END IF;
    IF p_Phone IS NULL OR p_Phone NOT REGEXP '^0[0-9]{9}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phone number must have 10 digits and start with 0';
    END IF;
    IF EXISTS (SELECT 1 FROM Users WHERE Email = p_Email) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This email is already used by another account';
    END IF;
    IF EXISTS (SELECT 1 FROM Users WHERE Phone = p_Phone) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This phone number is already used by another account';
    END IF;

    -- Age (RB3)
    IF p_BirthDate >= CURDATE() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Birth date must be before today';
    END IF;
    IF TIMESTAMPDIFF(YEAR, p_BirthDate, p_StartDate) < 18 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff member must be at least 18 years old on the start date';
    END IF;

    -- Salary, position, cinema
    IF p_Salary IS NULL OR p_Salary <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Salary must be greater than 0';
    END IF;
    IF p_Position IS NULL OR p_Position NOT IN ('Cashier','Manager') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Position must be Cashier or Manager';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM Cinema WHERE CinemaID = p_CinemaID) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The selected cinema does not exist';
    END IF;

    -- Supervisor (RB1, RB5, RB6)
    IF p_Position = 'Manager' AND p_SupervisorID IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A Manager cannot have a supervisor (the hierarchy has only 2 levels)';
    END IF;
    IF p_Position = 'Cashier' THEN
        IF p_SupervisorID IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A Cashier must have a supervisor';
        END IF;
        SELECT Position, Status, CinemaID, Salary
          INTO v_sup_pos, v_sup_status, v_sup_cinema, v_sup_salary
        FROM Staff WHERE UserID = p_SupervisorID;
        IF v_sup_pos IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The selected supervisor does not exist';
        END IF;
        IF v_sup_pos <> 'Manager' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The selected supervisor is not a Manager';
        END IF;
        IF v_sup_status <> 'Active' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The selected supervisor is not Active';
        END IF;
        IF v_sup_cinema <> p_CinemaID THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff member and supervisor must work at the same cinema';
        END IF;
        IF p_Salary >= v_sup_salary THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cashier salary must be lower than the supervisor salary';
        END IF;
    END IF;

    -- Write data
    START TRANSACTION;
        INSERT INTO Users (Name, BirthDate, Email, Phone, HashedPassword, UserType)
        VALUES (TRIM(p_Name), p_BirthDate, p_Email, p_Phone, SHA2(p_Password, 256), 'Staff');
        SET v_new_id = LAST_INSERT_ID();
        INSERT INTO Staff (UserID, StartDate, Salary, Status, Position, CinemaID, SupervisorID)
        VALUES (v_new_id, p_StartDate, p_Salary, 'Active', p_Position, p_CinemaID, p_SupervisorID);
    COMMIT;

    SELECT v_new_id AS NewUserID;
END $$

DROP PROCEDURE IF EXISTS UpdateStaff $$
CREATE PROCEDURE UpdateStaff(
    IN p_UserID        INT,
    IN p_Name          VARCHAR(100),
    IN p_BirthDate     DATE,
    IN p_Email         VARCHAR(100),
    IN p_Phone         VARCHAR(15),
    IN p_StartDate     DATE,
    IN p_Salary        DECIMAL(12,0),
    IN p_Position      VARCHAR(10),
    IN p_Status        VARCHAR(10),
    IN p_CinemaID      INT,
    IN p_SupervisorID  INT
)
BEGIN
    DECLARE v_old_pos VARCHAR(10);
    DECLARE v_old_status VARCHAR(10);
    DECLARE v_old_cinema INT;
    DECLARE v_sub_count INT DEFAULT 0;
    DECLARE v_max_sub_salary DECIMAL(12,0);
    DECLARE v_sup_pos VARCHAR(10);
    DECLARE v_sup_status VARCHAR(10);
    DECLARE v_sup_cinema INT;
    DECLARE v_sup_salary DECIMAL(12,0);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SELECT Position, Status, CinemaID INTO v_old_pos, v_old_status, v_old_cinema
    FROM Staff WHERE UserID = p_UserID;
    IF v_old_pos IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff member to update not found';
    END IF;

    IF p_Name IS NULL OR TRIM(p_Name) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff full name cannot be empty';
    END IF;
    IF p_BirthDate IS NULL OR p_StartDate IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Birth date and start date cannot be empty';
    END IF;
    IF p_Email IS NULL OR p_Email NOT REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid email format (e.g. name@gmail.com)';
    END IF;
    IF p_Phone IS NULL OR p_Phone NOT REGEXP '^0[0-9]{9}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phone number must have 10 digits and start with 0';
    END IF;
    IF EXISTS (SELECT 1 FROM Users WHERE Email = p_Email AND UserID <> p_UserID) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This email is already used by another account';
    END IF;
    IF EXISTS (SELECT 1 FROM Users WHERE Phone = p_Phone AND UserID <> p_UserID) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This phone number is already used by another account';
    END IF;
    IF TIMESTAMPDIFF(YEAR, p_BirthDate, p_StartDate) < 18 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff member must be at least 18 years old on the start date';
    END IF;
    IF p_Salary IS NULL OR p_Salary <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Salary must be greater than 0';
    END IF;
    IF p_Position IS NULL OR p_Position NOT IN ('Cashier','Manager') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Position must be Cashier or Manager';
    END IF;
    IF p_Status IS NULL OR p_Status NOT IN ('Active','Suspended','Resigned') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Status must be Active, Suspended or Resigned';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM Cinema WHERE CinemaID = p_CinemaID) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The selected cinema does not exist';
    END IF;

    -- If currently a Manager with subordinates (RB5, RB6)
    IF v_old_pos = 'Manager' THEN
        SELECT COUNT(*), MAX(Salary) INTO v_sub_count, v_max_sub_salary
        FROM Staff WHERE SupervisorID = p_UserID AND Status <> 'Resigned';
        IF v_sub_count > 0 THEN
            IF p_Position <> 'Manager' THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Manager still has subordinates and cannot change position';
            END IF;
            IF p_Status <> 'Active' AND v_old_status = 'Active' THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Manager still has subordinates; move them to another manager first';
            END IF;
            IF p_CinemaID <> v_old_cinema THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Manager still has subordinates and cannot move to another cinema';
            END IF;
            IF p_Salary <= v_max_sub_salary THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Manager salary must be higher than every subordinate salary';
            END IF;
        END IF;
    END IF;

    -- New supervisor (RB1, RB5, RB6)
    IF p_Position = 'Manager' AND p_SupervisorID IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A Manager cannot have a supervisor (the hierarchy has only 2 levels)';
    END IF;
    IF p_Position = 'Cashier' THEN
        IF p_SupervisorID IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A Cashier must have a supervisor';
        END IF;
        IF p_SupervisorID = p_UserID THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A staff member cannot supervise themselves';
        END IF;
        SELECT Position, Status, CinemaID, Salary
          INTO v_sup_pos, v_sup_status, v_sup_cinema, v_sup_salary
        FROM Staff WHERE UserID = p_SupervisorID;
        IF v_sup_pos IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The selected supervisor does not exist';
        END IF;
        IF v_sup_pos <> 'Manager' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The selected supervisor is not a Manager';
        END IF;
        IF v_sup_status <> 'Active' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The selected supervisor is not Active';
        END IF;
        IF v_sup_cinema <> p_CinemaID THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff member and supervisor must work at the same cinema';
        END IF;
        IF p_Salary >= v_sup_salary THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cashier salary must be lower than the supervisor salary';
        END IF;
    END IF;

    START TRANSACTION;
        UPDATE Users
           SET Name = TRIM(p_Name), BirthDate = p_BirthDate, Email = p_Email, Phone = p_Phone
         WHERE UserID = p_UserID;
        UPDATE Staff
           SET StartDate = p_StartDate, Salary = p_Salary, Position = p_Position,
               Status = p_Status, CinemaID = p_CinemaID, SupervisorID = p_SupervisorID
         WHERE UserID = p_UserID;
    COMMIT;
END $$

DROP PROCEDURE IF EXISTS DeleteStaff $$
CREATE PROCEDURE DeleteStaff(IN p_UserID INT)
BEGIN
    DECLARE v_status VARCHAR(10);
    DECLARE v_count INT;
    DECLARE v_msg VARCHAR(255);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SELECT Status INTO v_status FROM Staff WHERE UserID = p_UserID;
    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff member to delete not found';
    END IF;
    IF v_status <> 'Resigned' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only Resigned staff can be deleted. Change the status first';
    END IF;

    SELECT COUNT(*) INTO v_count FROM Staff WHERE SupervisorID = p_UserID;
    IF v_count > 0 THEN
        SET v_msg = CONCAT('Cannot delete: ', v_count, ' staff member(s) still have this person as supervisor');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    SELECT COUNT(*) INTO v_count FROM Booking WHERE StaffID = p_UserID;
    IF v_count > 0 THEN
        SET v_msg = CONCAT('Cannot delete: this staff member handled ', v_count, ' booking(s); keep them to preserve history');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    SELECT COUNT(*) INTO v_count FROM Ticket WHERE CheckInStaffID = p_UserID;
    IF v_count > 0 THEN
        SET v_msg = CONCAT('Cannot delete: this staff member checked ', v_count, ' ticket(s); keep them to preserve history');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    START TRANSACTION;
        DELETE FROM Staff WHERE UserID = p_UserID;
        DELETE FROM Users WHERE UserID = p_UserID;
    COMMIT;
END $$

-- 2.3  QUERY PROCEDURES

DROP PROCEDURE IF EXISTS ListStaff $$
CREATE PROCEDURE ListStaff(
    IN p_Keyword   VARCHAR(100),
    IN p_CinemaID  INT,
    IN p_Position  VARCHAR(10),
    IN p_Status    VARCHAR(10),
    IN p_SortBy    VARCHAR(20)
)
BEGIN
    SELECT  s.UserID,
            u.Name, u.BirthDate, u.Email, u.Phone,
            s.StartDate, s.Salary, s.Status, s.Position,
            s.CinemaID, c.CinemaName,
            s.SupervisorID, su.Name AS SupervisorName,
            (SELECT COUNT(*) FROM Booking b WHERE b.StaffID = s.UserID) AS ProcessedBookings
    FROM Staff s
    JOIN Users  u  ON u.UserID   = s.UserID
    JOIN Cinema c  ON c.CinemaID = s.CinemaID
    LEFT JOIN Users su ON su.UserID = s.SupervisorID
    WHERE (p_Keyword IS NULL OR p_Keyword = ''
           OR u.Name LIKE CONCAT('%', p_Keyword, '%')
           OR u.Email LIKE CONCAT('%', p_Keyword, '%')
           OR u.Phone LIKE CONCAT('%', p_Keyword, '%'))
      AND (p_CinemaID IS NULL OR s.CinemaID = p_CinemaID)
      AND (p_Position IS NULL OR p_Position = '' OR s.Position = p_Position)
      AND (p_Status   IS NULL OR p_Status   = '' OR s.Status   = p_Status)
    ORDER BY
        CASE WHEN p_SortBy = 'salary_asc'  THEN s.Salary END ASC,
        CASE WHEN p_SortBy = 'salary_desc' THEN s.Salary END DESC,
        CASE WHEN p_SortBy = 'start_date'  THEN s.StartDate END ASC,
        u.Name ASC;
END $$

DROP PROCEDURE IF EXISTS ValidateScreeningSchedule $$
CREATE PROCEDURE ValidateScreeningSchedule(
    IN p_cinema_id INT,
    IN p_room_number INT,
    IN p_screen_date DATE,
    IN p_start_time TIME,
    IN p_movie_id INT,
    IN p_old_cinema_id INT,
    IN p_old_room_number INT,
    IN p_old_screen_date DATE,
    IN p_old_start_time TIME
)
BEGIN
    DECLARE release_date DATE;
    DECLARE duration_minutes INT;
    DECLARE screening_start DATETIME;
    DECLARE screening_end DATETIME;
    DECLARE locked_room INT;

    SELECT m.ReleaseDate, m.Duration INTO release_date, duration_minutes
    FROM Movie AS m
    WHERE m.MovieID = p_movie_id
    FOR SHARE;

    IF p_screen_date < release_date THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Screening cannot start before the movie release date';
    END IF;

    SELECT r.RoomNumber INTO locked_room
    FROM ScreeningRoom AS r
    WHERE r.CinemaID = p_cinema_id AND r.RoomNumber = p_room_number
    FOR UPDATE;

    SET screening_start = TIMESTAMP(p_screen_date, p_start_time);
    SET screening_end = DATE_ADD(screening_start, INTERVAL duration_minutes MINUTE);

    IF EXISTS (
        SELECT 1
        FROM Screening AS s
        JOIN Movie AS m ON m.MovieID = s.MovieID
        WHERE s.CinemaID = p_cinema_id
          AND s.RoomNumber = p_room_number
          AND NOT (
              s.CinemaID <=> p_old_cinema_id
              AND s.RoomNumber <=> p_old_room_number
              AND s.ScreenDate <=> p_old_screen_date
              AND s.StartTime <=> p_old_start_time
          )
          AND screening_start < DATE_ADD(TIMESTAMP(s.ScreenDate, s.StartTime), INTERVAL m.Duration MINUTE)
          AND TIMESTAMP(s.ScreenDate, s.StartTime) < screening_end
        FOR SHARE
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Screening overlaps another screening in the same room';
    END IF;
END $$

DELIMITER ;

-- P2 (Tai): Review score statistics per movie — multi-table JOIN, aggregate,
-- GROUP BY, HAVING, WHERE, ORDER BY.
-- Based on the procedure by Tai, with names and parameters adjusted to match the database and backend.
-- A NULL parameter means no filter on that criterion. p_FromDate filters by review date.
DELIMITER $$

DROP PROCEDURE IF EXISTS ReviewStatsByMovie $$
CREATE PROCEDURE ReviewStatsByMovie(
    IN p_GenreID    INT,
    IN p_FromDate   DATE,
    IN p_MinReviews INT
)
BEGIN
    SELECT  m.MovieID,
            m.Title,
            m.Language,
            m.ReleaseDate,
            COUNT(mr.ReviewID)      AS TotalReviews,
            ROUND(AVG(mr.Score), 2) AS AvgScore,
            SUM(mr.LikeCount)       AS TotalLikes
    FROM Movie m
    JOIN MovieReview mr ON mr.MovieID = m.MovieID
    JOIN Review      r  ON r.ReviewID = mr.ReviewID
    WHERE (p_GenreID IS NULL OR EXISTS (
              SELECT 1 FROM MovieGenre mg
              WHERE mg.MovieID = m.MovieID AND mg.GenreID = p_GenreID))
      AND (p_FromDate IS NULL OR r.CreatedAt >= p_FromDate)
    GROUP BY m.MovieID, m.Title, m.Language, m.ReleaseDate
    HAVING COUNT(mr.ReviewID) >= COALESCE(p_MinReviews, 0)
    ORDER BY AvgScore DESC, TotalReviews DESC, m.Title;
END $$

DELIMITER ;
