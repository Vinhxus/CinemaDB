DELIMITER $$

CREATE PROCEDURE sp_GetMovieReviewStats(
    IN p_Language VARCHAR(50),
    IN p_MinAvgScore DECIMAL(3,2),
    IN p_MinReviewCount INT
)
BEGIN
    SELECT 
        m.MovieID,
        m.Title,
        m.Language,
        m.ReleaseDate,
        COUNT(mr.ReviewID) AS TotalReviews,
        ROUND(AVG(mr.Score), 2) AS AvgScore,
        COALESCE(SUM(mr.LikeCount), 0) AS TotalLikes
    FROM Movie m
    JOIN MovieReview mr ON m.MovieID = mr.MovieID
    JOIN Review r ON mr.ReviewID = r.ReviewID
    WHERE (p_Language IS NULL OR p_Language = '' OR m.Language = p_Language)
    GROUP BY m.MovieID, m.Title, m.Language, m.ReleaseDate
    HAVING AVG(mr.Score) >= COALESCE(p_MinAvgScore, 0)
       AND COUNT(mr.ReviewID) >= COALESCE(p_MinReviewCount, 1)
    ORDER BY AvgScore DESC, TotalReviews DESC;
END$$

CREATE FUNCTION fn_ValidateBookingCombo(p_BookingID VARCHAR(20))
RETURNS VARCHAR(255)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_BookingExists INT DEFAULT 0;
    DECLARE v_ReqTicketCount INT DEFAULT NULL;
    DECLARE v_ReqSeatType VARCHAR(20) DEFAULT NULL;
    DECLARE v_ReqFormat VARCHAR(10) DEFAULT NULL;
    
    DECLARE v_CurSeatType VARCHAR(20);
    DECLARE v_CurFormat VARCHAR(10);
    DECLARE v_ActualTicketCount INT DEFAULT 0;
    DECLARE v_Done INT DEFAULT 0;

    DECLARE cur_Tickets CURSOR FOR
        SELECT st.SeatType, sc.Format
        FROM Ticket t
        JOIN Seat st ON t.CinemaID = st.CinemaID 
                     AND t.RoomNumber = st.RoomNumber 
                     AND t.SeatRow = st.SeatRow 
                     AND t.SeatNumber = st.SeatNumber
        JOIN Screening sc ON t.CinemaID = sc.CinemaID 
                          AND t.RoomNumber = sc.RoomNumber 
                          AND t.Date = sc.Date 
                          AND t.Time = sc.Time
        WHERE t.BookingID = p_BookingID AND t.Status <> 'cancelled';

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_Done = 1;

    IF p_BookingID IS NULL OR TRIM(p_BookingID) = '' THEN
        RETURN 'Invalid Input: BookingID cannot be empty.';
    END IF;

    SELECT COUNT(*) INTO v_BookingExists FROM Booking WHERE BookingID = p_BookingID;
    IF v_BookingExists = 0 THEN
        RETURN 'Invalid Input: BookingID does not exist.';
    END IF;

    SELECT c.TicketCount, c.SeatType, c.Format
    INTO v_ReqTicketCount, v_ReqSeatType, v_ReqFormat
    FROM Order_Item oi
    JOIN Combo c ON oi.ProductID = c.ProductID
    WHERE oi.BookingID = p_BookingID AND c.TicketCount IS NOT NULL
    LIMIT 1;

    IF v_ReqTicketCount IS NULL THEN
        RETURN 'Valid: No ticket-included combo applied to this booking.';
    END IF;

    OPEN cur_Tickets;

    read_loop: LOOP
        FETCH cur_Tickets INTO v_CurSeatType, v_CurFormat;
        IF v_Done = 1 THEN
            LEAVE read_loop;
        END IF;

        SET v_ActualTicketCount = v_ActualTicketCount + 1;

        IF v_CurSeatType <> v_ReqSeatType THEN
            CLOSE cur_Tickets;
            RETURN CONCAT('Invalid Combo: SeatType mismatch (Expected ', v_ReqSeatType, ', found ', v_CurSeatType, ').');
        END IF;

        IF v_CurFormat <> v_ReqFormat THEN
            CLOSE cur_Tickets;
            RETURN CONCAT('Invalid Combo: Format mismatch (Expected ', v_ReqFormat, ', found ', v_CurFormat, ').');
        END IF;
    END LOOP;

    CLOSE cur_Tickets;

    IF v_ActualTicketCount <> v_ReqTicketCount THEN
        RETURN CONCAT('Invalid Combo: Ticket count mismatch (Expected ', v_ReqTicketCount, ', found ', v_ActualTicketCount, ').');
    END IF;

    RETURN 'Valid: Booking tickets match all Combo requirements.';
END$$

DELIMITER ;