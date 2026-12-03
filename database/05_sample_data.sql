-- =====================================================================
-- 05_sample_data.sql  —  Dữ liệu mẫu (mỗi bảng >= 5 dòng)
-- Chạy SAU CÙNG để các trigger kiểm tra luôn dữ liệu mẫu.
-- Mật khẩu mẫu của mọi tài khoản: 123456
-- =====================================================================
USE cinema;

-- ---------------------------------------------------------------------
-- MODULE 1 (Vinh)
-- ---------------------------------------------------------------------
INSERT INTO Cinema (CinemaID, CinemaName, Address) VALUES
(1, 'Cinema Quận 1',     '135 Hai Bà Trưng, Phường Bến Nghé, Quận 1, TP.HCM'),
(2, 'Cinema Thủ Đức',    '216 Võ Văn Ngân, Phường Bình Thọ, TP. Thủ Đức, TP.HCM'),
(3, 'Cinema Gò Vấp',     '242 Nguyễn Văn Lượng, Phường 10, Quận Gò Vấp, TP.HCM'),
(4, 'Cinema Quận 7',     '1058 Nguyễn Văn Linh, Phường Tân Phong, Quận 7, TP.HCM'),
(5, 'Cinema Tân Bình',   '60A Trường Sơn, Phường 2, Quận Tân Bình, TP.HCM');

-- Users 1-5: Manager | 6-10: Cashier | 11-16: Client
INSERT INTO Users (UserID, Name, BirthDate, Email, Phone, HashedPassword, UserType) VALUES
(1,  'Trần Minh Quân',     '1985-03-12', 'quan.tran@cinema.vn',    '0901000001', SHA2('123456',256), 'Staff'),
(2,  'Nguyễn Thị Lan',     '1988-07-25', 'lan.nguyen@cinema.vn',   '0901000002', SHA2('123456',256), 'Staff'),
(3,  'Lê Văn Phúc',        '1983-11-02', 'phuc.le@cinema.vn',      '0901000003', SHA2('123456',256), 'Staff'),
(4,  'Phạm Thu Hà',        '1990-01-18', 'ha.pham@cinema.vn',      '0901000004', SHA2('123456',256), 'Staff'),
(5,  'Võ Đức Thắng',       '1987-09-30', 'thang.vo@cinema.vn',     '0901000005', SHA2('123456',256), 'Staff'),
(6,  'Đặng Gia Huy',       '2001-04-05', 'huy.dang@cinema.vn',     '0901000006', SHA2('123456',256), 'Staff'),
(7,  'Bùi Ngọc Ánh',       '2002-12-14', 'anh.bui@cinema.vn',      '0901000007', SHA2('123456',256), 'Staff'),
(8,  'Hoàng Tuấn Kiệt',    '2000-06-21', 'kiet.hoang@cinema.vn',   '0901000008', SHA2('123456',256), 'Staff'),
(9,  'Ngô Mỹ Linh',        '2003-02-09', 'linh.ngo@cinema.vn',     '0901000009', SHA2('123456',256), 'Staff'),
(10, 'Huỳnh Bảo Long',     '1999-08-17', 'long.huynh@cinema.vn',   '0901000010', SHA2('123456',256), 'Staff'),
(11, 'Nguyễn Hoàng Nam',   '2004-05-10', 'nam.nguyen@gmail.com',   '0912000011', SHA2('123456',256), 'Client'),
(12, 'Trương Khánh Vy',    '2003-10-22', 'vy.truong@gmail.com',    '0912000012', SHA2('123456',256), 'Client'),
(13, 'Lý Thanh Tùng',      '1995-01-03', 'tung.ly@gmail.com',      '0912000013', SHA2('123456',256), 'Client'),
(14, 'Mai Phương Thảo',    '1998-07-07', 'thao.mai@gmail.com',     '0912000014', SHA2('123456',256), 'Client'),
(15, 'Đỗ Quốc Bảo',        '2005-11-28', 'bao.do@gmail.com',       '0912000015', SHA2('123456',256), 'Client'),
(16, 'Phan Hải Yến',       '1992-04-16', 'yen.phan@gmail.com',     '0912000016', SHA2('123456',256), 'Client');

INSERT INTO Client (UserID, Address, RewardPoints) VALUES
(11, '12 Lý Thường Kiệt, Quận 10, TP.HCM',       0),
(12, '45 Nguyễn Trãi, Quận 5, TP.HCM',           0),
(13, '88 Điện Biên Phủ, Bình Thạnh, TP.HCM',     0),
(14, '7 Lê Văn Việt, TP. Thủ Đức, TP.HCM',       0),
(15, '101 Quang Trung, Gò Vấp, TP.HCM',          0),
(16, '23 Cộng Hòa, Tân Bình, TP.HCM',            0);
-- RewardPoints để 0: sẽ được trigger 2.2.2 cộng khi có thanh toán thành công

-- Manager trước (không có SupervisorID), rồi Cashier
INSERT INTO Staff (UserID, StartDate, Salary, Status, Position, CinemaID, SupervisorID) VALUES
(1, '2015-06-01', 32000000, 'Active', 'Manager', 1, NULL),
(2, '2017-03-15', 30000000, 'Active', 'Manager', 2, NULL),
(3, '2014-09-01', 31000000, 'Active', 'Manager', 3, NULL),
(4, '2019-01-10', 28000000, 'Active', 'Manager', 4, NULL),
(5, '2016-11-20', 29000000, 'Active', 'Manager', 5, NULL);

INSERT INTO Staff (UserID, StartDate, Salary, Status, Position, CinemaID, SupervisorID) VALUES
(6,  '2022-07-01', 8500000, 'Active',    'Cashier', 1, 1),
(7,  '2023-02-15', 8000000, 'Active',    'Cashier', 1, 1),
(8,  '2021-05-10', 9000000, 'Active',    'Cashier', 2, 2),
(9,  '2023-09-01', 7500000, 'Suspended', 'Cashier', 3, 3),
(10, '2020-12-01', 9500000, 'Resigned',  'Cashier', 4, 4);

-- ---------------------------------------------------------------------
-- MODULE 2 (Ca)
-- ---------------------------------------------------------------------
INSERT INTO ScreeningRoom (CinemaID, RoomNumber, RoomType, Capacity) VALUES
(1, 1, 'Standard',   0),
(1, 2, 'IMAX',       0),
(2, 1, '4DX',        0),
(3, 1, 'Gold Class', 0),
(4, 1, 'Standard',   0);

INSERT INTO Seat (CinemaID, RoomNumber, SeatRow, SeatNumber, SeatType) VALUES
(1, 1, 'A', 1, 'Standard'),
(1, 1, 'A', 2, 'Standard'),
(1, 2, 'A', 1, 'VIP'),
(2, 1, 'A', 1, 'Couple'),
(3, 1, 'A', 1, 'VIP');

INSERT INTO Movie (MovieID, Title, Duration, ReleaseDate, Description, AgeRating, Language) VALUES
(1, N'Chuyến Tàu Cuối',          110, '2024-01-12', N'Một nhà báo lần theo manh mối trên chuyến tàu đêm.', 'T13', N'Tiếng Việt'),
(2, N'Mùa Hè Ở Hội An',           95, '2024-03-08', N'Hai người bạn mở lại tiệm ảnh cũ của gia đình.',      'P',   N'Tiếng Việt'),
(3, N'Vượt Qua Tầng Mây',        120, '2024-05-17', N'Một phi công dẫn đội cứu hộ qua vùng núi.',           'T13', N'Tiếng Việt'),
(4, N'Bản Đồ Của Biển',          105, '2024-07-19', N'Một thợ lặn tìm lại bản đồ của cha mình.',             'K',   N'Tiếng Việt'),
(5, N'Thành Phố Không Ngủ',      100, '2024-09-06', N'Một nhạc công đi tìm cảm hứng dọc những con phố đêm.', 'T16', N'Tiếng Việt');

INSERT INTO Genre (GenreID, GenreName, Description) VALUES
(1, N'Bí ẩn',       N'Câu chuyện xoay quanh việc giải mã bí ẩn.'),
(2, N'Hài',         N'Câu chuyện có tình huống hài hước.'),
(3, N'Hành động',   N'Câu chuyện có các pha hành động và cứu hộ.'),
(4, N'Phiêu lưu',   N'Câu chuyện về hành trình khám phá.'),
(5, N'Chính kịch',  N'Câu chuyện tập trung vào những lựa chọn của nhân vật.');

INSERT INTO MovieGenre (MovieID, GenreID) VALUES
(1, 1),
(2, 2),
(3, 3),
(4, 4),
(5, 5);

INSERT INTO Actor (ActorID, ActorName, DateOfBirth) VALUES
(1, N'Nguyễn Minh An',  '1986-02-14'),
(2, N'Lê Ngọc Hân',     '1994-06-21'),
(3, N'Trần Gia Bảo',    '1989-11-03'),
(4, N'Phạm Thùy Linh',  '1997-04-18'),
(5, N'Võ Hoàng Sơn',    '1991-09-27');

INSERT INTO Perform (MovieID, ActorID) VALUES
(1, 1),
(2, 2),
(3, 3),
(4, 4),
(5, 5);

INSERT INTO PerformRole (MovieID, ActorID, Role) VALUES
(1, 1, N'Nhà báo Khải'),
(2, 2, N'Nhiếp ảnh gia Mai'),
(3, 3, N'Phi công Duy'),
(4, 4, N'Thợ lặn Vy'),
(5, 5, N'Nhạc công Nam');

SET @module2_screen_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY);

INSERT INTO Screening (CinemaID, RoomNumber, ScreenDate, StartTime, MovieID, Format) VALUES
(1, 1, @module2_screen_date, '10:00:00', 1, '2D'),
(1, 1, @module2_screen_date, '11:50:00', 2, '2D'),
(1, 2, @module2_screen_date, '10:00:00', 3, '3D'),
(2, 1, @module2_screen_date, '14:00:00', 4, '3D'),
(3, 1, @module2_screen_date, '18:30:00', 5, '2D');


-- ---------------------------------------------------------------------
-- MODULE 4 phần TicketCombo (Tài) — cần có trước Booking
-- ---------------------------------------------------------------------
INSERT INTO TicketCombo (TicketComboID, ComboName, StartDate, EndDate, Format, SeatType, SeatCount, ComboPrice) VALUES
(1, 'Combo đôi ghế thường 2D', DATE_SUB(CURDATE(), INTERVAL 30 DAY), DATE_ADD(CURDATE(), INTERVAL 60 DAY), '2D', 'Standard', 2, 150000),
(2, 'Combo VIP 3D',            DATE_SUB(CURDATE(), INTERVAL 15 DAY), DATE_ADD(CURDATE(), INTERVAL 45 DAY), '3D', 'VIP',      1, 160000),
(3, 'Combo ghế đôi 3D',        DATE_SUB(CURDATE(), INTERVAL 10 DAY), DATE_ADD(CURDATE(), INTERVAL 30 DAY), '3D', 'Couple',   1, 200000),
(4, 'Combo VIP 2D',            DATE_SUB(CURDATE(), INTERVAL 5 DAY),  DATE_ADD(CURDATE(), INTERVAL 20 DAY), '2D', 'VIP',      1, 220000),
(5, 'Combo nhóm 4 người 2D',   DATE_SUB(CURDATE(), INTERVAL 1 DAY),  DATE_ADD(CURDATE(), INTERVAL 90 DAY), '2D', 'Standard', 4, 280000);

SET @d   = @module2_screen_date;
SET @now = NOW();

INSERT INTO Promotion (PromotionID, PromoCode, PromotionName, DiscountType, DiscountValue, StartDate, EndDate, UsageLimit) VALUES
(1, 'WELCOME10', 'Welcome offer 10% for new members', 'Percentage', 10,    DATE_SUB(CURDATE(), INTERVAL 30 DAY), DATE_ADD(CURDATE(), INTERVAL 60 DAY), 100),
(2, 'STUDENT20', 'Student discount 20%',              'Percentage', 20,    DATE_SUB(CURDATE(), INTERVAL 10 DAY), DATE_ADD(CURDATE(), INTERVAL 30 DAY), 50),
(3, 'GIAM30K',   'Discount 30,000 VND per booking',   'Fixed',      30000, DATE_SUB(CURDATE(), INTERVAL 5 DAY),  DATE_ADD(CURDATE(), INTERVAL 25 DAY), 20),
(4, 'TET2026',   'Lunar New Year 50,000 VND (ended)', 'Fixed',      50000, DATE_SUB(CURDATE(), INTERVAL 90 DAY), DATE_SUB(CURDATE(), INTERVAL 60 DAY), 200),
(5, 'VIPONLY15', 'VIP flash sale 15%, one booking',   'Percentage', 15,    DATE_SUB(CURDATE(), INTERVAL 1 DAY),  DATE_ADD(CURDATE(), INTERVAL 10 DAY), 1);

INSERT INTO Booking (BookingID, ClientID, StaffID, PromotionID, TicketComboID, BookingTime, Channel, Status) VALUES
(1, 11, NULL, 1,    NULL, DATE_SUB(@now, INTERVAL 6 MINUTE), 'Online',  'Paid'),
(2, 12, 6,    NULL, NULL, DATE_SUB(@now, INTERVAL 5 MINUTE), 'Counter', 'Paid'),
(3, 13, 8,    3,    NULL, DATE_SUB(@now, INTERVAL 5 MINUTE), 'Counter', 'Paid'),
(4, 14, NULL, NULL, NULL, DATE_SUB(@now, INTERVAL 1 MINUTE), 'Online',  'Holding'),
(5, 15, NULL, NULL, NULL, DATE_SUB(@now, INTERVAL 2 HOUR),   'Online',  'Expired'),
(6, 16, 7,    2,    NULL, DATE_SUB(@now, INTERVAL 4 MINUTE), 'Counter', 'Paid'),
(7, 12, NULL, 5,    NULL, DATE_SUB(@now, INTERVAL 3 MINUTE), 'Online',  'Paid');

INSERT INTO Ticket (BookingID, TicketNo, CinemaID, RoomNumber, SeatRow, SeatNumber, ScreenDate, StartTime, Price) VALUES
(1, 1, 1, 1, 'A', 1, @d, '10:00:00',  90000),
(1, 2, 1, 1, 'A', 2, @d, '10:00:00',  90000),
(2, 1, 1, 2, 'A', 1, @d, '10:00:00', 180000),
(3, 1, 2, 1, 'A', 1, @d, '14:00:00', 220000),
(4, 1, 3, 1, 'A', 1, @d, '18:30:00', 250000),
(5, 1, 1, 1, 'A', 1, @d, '11:50:00',  90000),
(6, 1, 1, 1, 'A', 1, @d, '11:50:00',  90000),
(6, 2, 1, 1, 'A', 2, @d, '11:50:00',  90000);

INSERT INTO Payment (PaymentID, BookingID, Amount, Method, Partner, Status, PaymentTime, TransactionRef) VALUES
(1, 1, 162000, 'EWallet', 'MoMo',        'Failed',  DATE_SUB(@now, INTERVAL 5 MINUTE), 'MOMO-240001'),
(2, 1, 162000, 'EWallet', 'MoMo',        'Pending', DATE_SUB(@now, INTERVAL 4 MINUTE), 'MOMO-240002'),
(3, 2, 180000, 'Cash',    NULL,          'Pending', DATE_SUB(@now, INTERVAL 4 MINUTE), NULL),
(4, 3, 190000, 'Card',    'Vietcombank', 'Pending', DATE_SUB(@now, INTERVAL 3 MINUTE), 'VCB-88120345'),
(5, 4, 250000, 'EWallet', 'ZaloPay',     'Pending', @now,                              'ZLP-55001'),
(6, 6, 144000, 'Cash',    NULL,          'Pending', DATE_SUB(@now, INTERVAL 3 MINUTE), NULL);

UPDATE Payment SET Status = 'Success' WHERE PaymentID IN (2, 3, 4, 6);

UPDATE Ticket SET Status = 'Cancelled' WHERE BookingID = 6 AND TicketNo = 2;

INSERT INTO Ticket (BookingID, TicketNo, CinemaID, RoomNumber, SeatRow, SeatNumber, ScreenDate, StartTime, Price) VALUES
(7, 1, 1, 1, 'A', 2, @d, '11:50:00',  90000);
INSERT INTO Payment (PaymentID, BookingID, Amount, Method, Partner, Status, PaymentTime, TransactionRef) VALUES
(7, 7, 76500, 'Card', 'Techcombank', 'Pending', DATE_SUB(@now, INTERVAL 2 MINUTE), 'TCB-70012398');
UPDATE Payment SET Status = 'Success' WHERE PaymentID = 7;

-- ---------------------------------------------------------------------
-- MODULE 4 (Tài)
-- ---------------------------------------------------------------------
-- Sản phẩm 1-5: món lẻ | 6-10: combo bắp nước
INSERT INTO Product (ProductID, ProductName, Description, Price, ProductType) VALUES
(1,  'Bắp rang bơ vừa',   'Bắp rang vị bơ, cỡ M',          55000,  'SingleItem'),
(2,  'Bắp phô mai lớn',   'Bắp rang vị phô mai, cỡ L',     69000,  'SingleItem'),
(3,  'Coca-Cola vừa',     'Nước ngọt có ga, cỡ M',         32000,  'SingleItem'),
(4,  'Trà đào lớn',       'Trà đào, cỡ L',                 39000,  'SingleItem'),
(5,  'Snack khoai tây',   'Khoai tây lát vị tự nhiên',     25000,  'SingleItem'),
(6,  'Combo Solo',        '1 bắp vừa + 1 Coca',            87000,  'FoodCombo'),
(7,  'Combo Đôi',         '1 bắp lớn + 2 Coca',            133000, 'FoodCombo'),
(8,  'Combo Trà Đào',     '1 bắp vừa + 1 trà đào',         94000,  'FoodCombo'),
(9,  'Combo Ăn Vặt',      '1 snack + 1 Coca',              57000,  'FoodCombo'),
(10, 'Combo Gia Đình',    '2 bắp lớn + 4 Coca',            266000, 'FoodCombo');

INSERT INTO SingleItem (ProductID, Category, Size, Flavor) VALUES
(1, 'Popcorn', 'M',  'Bơ'),
(2, 'Popcorn', 'L',  'Phô mai'),
(3, 'Drink',   'M',  'Cola'),
(4, 'Drink',   'L',  'Đào'),
(5, 'Snack',   NULL, 'Tự nhiên');

INSERT INTO FoodCombo (ProductID, StartDate, EndDate, DiscountPrice) VALUES
(6,  DATE_SUB(CURDATE(), INTERVAL 30 DAY), DATE_ADD(CURDATE(), INTERVAL 60 DAY), 79000),
(7,  DATE_SUB(CURDATE(), INTERVAL 30 DAY), DATE_ADD(CURDATE(), INTERVAL 60 DAY), 115000),
(8,  DATE_SUB(CURDATE(), INTERVAL 10 DAY), DATE_ADD(CURDATE(), INTERVAL 30 DAY), 85000),
(9,  DATE_SUB(CURDATE(), INTERVAL 10 DAY), DATE_ADD(CURDATE(), INTERVAL 30 DAY), 49000),
(10, DATE_SUB(CURDATE(), INTERVAL 5 DAY),  DATE_ADD(CURDATE(), INTERVAL 90 DAY), 229000);

INSERT INTO ComboDetail (FoodComboID, SingleItemID, Quantity) VALUES
(6, 1, 1), (6, 3, 1),
(7, 2, 1), (7, 3, 2),
(8, 1, 1), (8, 4, 1),
(9, 5, 1), (9, 3, 1),
(10, 2, 2), (10, 3, 4);

-- Booking 8-11 dùng TicketCombo để demo hàm fn_CheckTicketCombo:
--   8: hợp lệ | 9: thiếu vé | 10: sai định dạng | 11: sai loại ghế
-- Dùng suất chiếu riêng vì ghế của các suất ở trên đã được đặt.
SET @d2 = DATE_ADD(@d, INTERVAL 1 DAY);

INSERT INTO Screening (CinemaID, RoomNumber, ScreenDate, StartTime, MovieID, Format) VALUES
(1, 1, @d2, '10:00:00', 1, '2D'),
(1, 1, @d2, '13:00:00', 2, '2D'),
(1, 2, @d2, '10:00:00', 3, '2D'),
(3, 1, @d2, '18:30:00', 5, '2D');

INSERT INTO Booking (BookingID, ClientID, StaffID, PromotionID, TicketComboID, BookingTime, Channel, Status) VALUES
(8,  11, NULL, NULL, 1, DATE_SUB(@now, INTERVAL 3 MINUTE), 'Online',  'Paid'),
(9,  14, 6,    NULL, 1, DATE_SUB(@now, INTERVAL 2 MINUTE), 'Counter', 'Holding'),
(10, 15, NULL, NULL, 2, DATE_SUB(@now, INTERVAL 2 MINUTE), 'Online',  'Holding'),
(11, 16, NULL, NULL, 1, DATE_SUB(@now, INTERVAL 1 MINUTE), 'Online',  'Holding');

INSERT INTO Ticket (BookingID, TicketNo, CinemaID, RoomNumber, SeatRow, SeatNumber, ScreenDate, StartTime, Price) VALUES
(8,  1, 1, 1, 'A', 1, @d2, '10:00:00',  90000),
(8,  2, 1, 1, 'A', 2, @d2, '10:00:00',  90000),
(9,  1, 1, 1, 'A', 1, @d2, '13:00:00',  90000),
(10, 1, 3, 1, 'A', 1, @d2, '18:30:00', 250000),
(11, 1, 1, 2, 'A', 1, @d2, '10:00:00', 180000);

INSERT INTO OrderItem (BookingID, ProductID, Quantity, UnitPrice) VALUES
(8,  7, 1, 115000),
(8,  5, 2, 25000),
(8,  4, 1, 39000),
(9,  6, 1, 79000),
(10, 8, 1, 85000),
(11, 3, 2, 32000);

-- Thanh toán booking 8: lấy đúng TotalAmount do trigger tính
INSERT INTO Payment (PaymentID, BookingID, Amount, Method, Partner, Status, PaymentTime, TransactionRef)
SELECT 8, BookingID, TotalAmount, 'EWallet', 'MoMo', 'Pending', @now, 'MOMO-240008'
FROM Booking WHERE BookingID = 8;
UPDATE Payment SET Status = 'Success' WHERE PaymentID = 8;

-- Review chỉ viết trên booking đã thanh toán (1, 2, 3, 6, 7), đúng khách và đúng phim / rạp
INSERT INTO Review (ReviewID, ClientID, BookingID, Comment, CreatedAt, ReviewType) VALUES
(1,  11, 1, 'Cốt truyện cuốn hút, đoạn kết bất ngờ.',   DATE_SUB(@now, INTERVAL 5 DAY),    'Movie'),
(2,  12, 2, 'Cảnh quay vùng núi rất đẹp.',              DATE_SUB(@now, INTERVAL 4 DAY),    'Movie'),
(3,  13, 3, 'Nội dung ổn nhưng hơi dài.',               DATE_SUB(@now, INTERVAL 3 DAY),    'Movie'),
(4,  16, 6, 'Nhẹ nhàng, xem rất dễ chịu.',              DATE_SUB(@now, INTERVAL 2 DAY),    'Movie'),
(5,  12, 7, 'Hình ảnh Hội An đẹp, nhịp phim hơi chậm.', DATE_SUB(@now, INTERVAL 1 DAY),    'Movie'),
(6,  11, 1, 'Phòng chiếu sạch sẽ.',                     DATE_SUB(@now, INTERVAL 5 DAY),    'Service'),
(7,  12, 2, 'Âm thanh phòng IMAX rất tốt.',             DATE_SUB(@now, INTERVAL 4 DAY),    'Service'),
(8,  13, 3, 'Phải xếp hàng chờ hơi lâu.',               DATE_SUB(@now, INTERVAL 3 DAY),    'Service'),
(9,  16, 6, 'Nhân viên hỗ trợ nhiệt tình.',             DATE_SUB(@now, INTERVAL 2 DAY),    'Service'),
(10, 12, 7, 'Máy lạnh hơi yếu.',                        DATE_SUB(@now, INTERVAL 1 DAY),    'Service');

INSERT INTO MovieReview (ReviewID, MovieID, Score, LikeCount) VALUES
(1, 1, 5, 12),
(2, 3, 4, 7),
(3, 4, 3, 2),
(4, 2, 5, 9),
(5, 2, 4, 3);

INSERT INTO ServiceReview (ReviewID, CinemaID, Score, Status) VALUES
(6,  1, 5, 'Published'),
(7,  1, 4, 'Published'),
(8,  2, 3, 'Pending'),
(9,  1, 5, 'Published'),
(10, 1, 2, 'Hidden');
