USE cinema;
SET @d = DATE_ADD(CURDATE(), INTERVAL 1 DAY);

INSERT INTO Booking (ClientID, Channel, Status) VALUES (14, 'Online', 'Holding');
SET @b = LAST_INSERT_ID();

INSERT INTO Ticket (BookingID, TicketNo, CinemaID, RoomNumber, SeatRow, SeatNumber, ScreenDate, StartTime, Price)
VALUES (@b, 1, 1, 1, 'A', 1, @d, '10:00:00', 90000);

UPDATE Ticket SET Status = 'Cancelled' WHERE BookingID = 4 AND TicketNo = 1;
INSERT INTO Ticket (BookingID, TicketNo, CinemaID, RoomNumber, SeatRow, SeatNumber, ScreenDate, StartTime, Price)
VALUES (@b, 1, 3, 1, 'A', 1, @d, '18:30:00', 250000);

INSERT INTO Booking (ClientID, PromotionID, Channel, Status) VALUES (15, 4, 'Online', 'Holding');
INSERT INTO Booking (ClientID, PromotionID, Channel, Status) VALUES (15, 5, 'Online', 'Holding');

SELECT BookingID, TotalAmount, EarnedPoints FROM Booking WHERE BookingID = @b;
INSERT INTO OrderItem (BookingID, ProductID, Quantity, UnitPrice) VALUES (@b, 3, 2, 32000);
SELECT BookingID, TotalAmount, EarnedPoints FROM Booking WHERE BookingID = @b;
UPDATE Booking SET PromotionID = 1 WHERE BookingID = @b;
SELECT BookingID, TotalAmount, EarnedPoints FROM Booking WHERE BookingID = @b;

SELECT UserID, RewardPoints FROM Client WHERE UserID = 14;
INSERT INTO Payment (BookingID, Amount, Method, Status) VALUES (@b, 282600, 'Cash', 'Pending');
UPDATE Payment SET Status = 'Success' WHERE PaymentID = LAST_INSERT_ID();
UPDATE Booking SET Status = 'Paid' WHERE BookingID = @b;
SELECT BookingID, TotalAmount, EarnedPoints FROM Booking WHERE BookingID = @b;
SELECT UserID, RewardPoints FROM Client WHERE UserID = 14;

UPDATE Ticket SET Status = 'Cancelled' WHERE BookingID = @b AND TicketNo = 1;
SELECT BookingID, TotalAmount, EarnedPoints FROM Booking WHERE BookingID = @b;
SELECT UserID, RewardPoints FROM Client WHERE UserID = 14;

UPDATE Ticket SET Status = 'Cancelled' WHERE BookingID = 1 AND TicketNo = 1;
UPDATE Ticket SET Status = 'Exchanged' WHERE BookingID = 3 AND TicketNo = 1;
