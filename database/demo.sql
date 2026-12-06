-- demo.sql  —  Câu lệnh demo khi thuyết trình (chạy SAU 01 → 05, trên dữ liệu mới)
-- Chạy TỪNG câu một (Ctrl+Enter trong Workbench), theo thứ tự từ trên xuống.
--   [OK]    câu phải chạy thành công
--   [ERROR] câu phải bị chặn, kèm thông báo lỗi cụ thể (ghi ngay bên trên câu lệnh)
-- Nên chạy theo thứ tự Vinh → Ca → Hoàng → Tài. Chạy lại 01 → 05 để demo lại từ đầu.
USE cinema;

SET @d  = DATE_ADD(CURDATE(), INTERVAL 1 DAY); -- ngày chiếu của dữ liệu mẫu (ngày mai)
SET @d2 = DATE_ADD(CURDATE(), INTERVAL 2 DAY); -- ngày chiếu thứ hai (ngày kia)

-- demo_Vinh   (2.1 InsertStaff / UpdateStaff / DeleteStaff, 2.3 P1 ListStaff,
--              trigger ràng buộc Module 1)

-- ---------- 2.1 InsertStaff ----------
-- [OK] Thêm cashier hợp lệ vào rạp 2, quản lý là UserID 2
CALL InsertStaff('Lâm Chí Thanh', '2002-03-03', 'thanh.lam@cinema.vn', '0901000020', '123456',
                 '2024-08-01', 7800000, 'Cashier', 2, 2);
CALL ListStaff('Lâm Chí Thanh', NULL, NULL, NULL, 'name'); -- kiểm tra đã thêm

-- [ERROR] Staff member must be at least 18 years old on the start date
CALL InsertStaff('Nguyễn Nhỏ', '2008-05-01', 'nho@cinema.vn', '0901000021', '123456',
                 '2025-01-01', 7000000, 'Cashier', 1, 1);
-- [ERROR] Invalid email format (e.g. name@gmail.com)
CALL InsertStaff('Sai Email', '2000-01-01', 'saiemail.com', '0901000022', '123456',
                 '2024-01-01', 7000000, 'Cashier', 1, 1);
-- [ERROR] Phone number must have 10 digits and start with 0
CALL InsertStaff('Sai Phone', '2000-01-01', 'saiphone@cinema.vn', '12345', '123456',
                 '2024-01-01', 7000000, 'Cashier', 1, 1);
-- [ERROR] This phone number is already used by another account
CALL InsertStaff('Trùng Phone', '2000-01-01', 'trung@cinema.vn', '0901000001', '123456',
                 '2024-01-01', 7000000, 'Cashier', 1, 1);
-- [ERROR] Cashier salary must be lower than the supervisor salary
CALL InsertStaff('Lương Cao', '2000-01-01', 'luongcao@cinema.vn', '0901000023', '123456',
                 '2024-01-01', 40000000, 'Cashier', 1, 1);
-- [ERROR] Staff member and supervisor must work at the same cinema
CALL InsertStaff('Khác Rạp', '2000-01-01', 'khacrap@cinema.vn', '0901000024', '123456',
                 '2024-01-01', 7000000, 'Cashier', 1, 2);
-- [ERROR] The selected supervisor is not a Manager
CALL InsertStaff('Sai Cấp', '2000-01-01', 'saicap@cinema.vn', '0901000025', '123456',
                 '2024-01-01', 7000000, 'Cashier', 1, 6);
-- [ERROR] A Cashier must have a supervisor
CALL InsertStaff('Không Sếp', '2000-01-01', 'khongsep@cinema.vn', '0901000026', '123456',
                 '2024-01-01', 7000000, 'Cashier', 1, NULL);

-- ---------- 2.1 UpdateStaff ----------
-- [OK] Tăng lương cashier 6
CALL UpdateStaff(6, 'Hoang Quoc Vinh', '2001-04-05', 'vinh.hoang@cinema.vn', '0901000006',
                 '2022-07-01', 8800000, 'Cashier', 'Active', 1, 1);
-- [ERROR] Manager still has subordinates; move them to another manager first
CALL UpdateStaff(1, 'Trần Minh Quân', '1985-03-12', 'quan.tran@cinema.vn', '0901000001',
                 '2015-06-01', 32000000, 'Manager', 'Resigned', 1, NULL);
-- [ERROR] Manager salary must be higher than every subordinate salary
CALL UpdateStaff(1, 'Trần Minh Quân', '1985-03-12', 'quan.tran@cinema.vn', '0901000001',
                 '2015-06-01', 8000000, 'Manager', 'Active', 1, NULL);
-- [ERROR] This email is already used by another account
CALL UpdateStaff(6, 'Đặng Gia Huy', '2001-04-05', 'lan.nguyen@cinema.vn', '0901000006',
                 '2022-07-01', 8800000, 'Cashier', 'Active', 1, 1);

-- ---------- 2.1 DeleteStaff ----------
-- [ERROR] Only Resigned staff can be deleted. Change the status first
CALL DeleteStaff(6);
-- [OK] Cho cashier 8 nghỉ việc
CALL UpdateStaff(8, 'Hoàng Tuấn Kiệt', '2000-06-21', 'kiet.hoang@cinema.vn', '0901000008',
                 '2021-05-10', 9000000, 'Cashier', 'Resigned', 2, 2);
-- [ERROR] Cannot delete: this staff member handled 1 booking(s); keep them to preserve history
CALL DeleteStaff(8);
-- [OK] Nhân viên 10 đã Resigned, không có booking / vé soát
CALL DeleteStaff(10);

-- ---------- 2.3 P1 ListStaff (từ khóa, rạp, chức vụ, trạng thái, sắp xếp) ----------
CALL ListStaff(NULL, NULL, NULL, NULL, 'name');  -- tất cả, theo tên
CALL ListStaff('nguyễn', NULL, NULL, NULL, 'salary_desc'); -- tìm theo tên, lương giảm dần
CALL ListStaff(NULL, 1, 'Cashier', 'Active', 'start_date'); -- rạp 1, cashier đang làm
CALL ListStaff('0901', NULL, 'Manager', NULL, 'salary_asc'); -- tìm theo số điện thoại

-- ---------- Trigger ràng buộc Module 1 ----------
-- [ERROR] trg_staff_bu: Staff member must be at least 18 years old on the start date
UPDATE Staff SET StartDate = '2015-01-01' WHERE UserID = 9;
-- [ERROR] trg_users_bu: Account type (Client/Staff) cannot be changed
UPDATE Users SET UserType = 'Client' WHERE UserID = 6;
-- [ERROR] trg_client_bi: This account is not of UserType Client and cannot be added to the Client table
INSERT INTO Client (UserID, Address) VALUES (1, 'Test');
-- [ERROR] trg_staff_bu: Staff member and supervisor must work at the same cinema
UPDATE Staff SET SupervisorID = 2 WHERE UserID = 7;
-- [ERROR] trg_booking_staff_active: The selling staff member is not Active (nhân viên 9 đang Suspended)
INSERT INTO Booking (ClientID, StaffID, Channel) VALUES (13, 9, 'Counter');


-- demo_Ca   (2.2.1 trigger lịch chiếu không chồng giờ, 2.4 F1 RoomOccupancyRate,
--            Capacity của phòng = số ghế)


-- ---------- 2.4 F1 RoomOccupancyRate(rạp, phòng, ngày) ----------
-- Dùng cursor duyệt các suất chiếu của phòng trong ngày, cộng số ghế đã bán / tổng số ghế.
SELECT RoomOccupancyRate(1, 1, @d)  AS `Rap 1 phong 1 ngay mai (%)`;   -- 100.00
SELECT RoomOccupancyRate(1, 1, @d2) AS `Rap 1 phong 1 ngay kia (%)`;   -- 75.00
SELECT RoomOccupancyRate(2, 1, @d)  AS `Rap 2 phong 1 ngay mai (%)`;   -- 100.00
SELECT RoomOccupancyRate(1, 1, CURDATE()) AS `Khong co suat chieu`;       -- NULL
-- [ERROR] Cinema ID, room number, and screening date must be valid
SELECT RoomOccupancyRate(0, 1, @d);
-- [ERROR] Screening room does not exist
SELECT RoomOccupancyRate(1, 9, @d);

-- ---------- Capacity = số ghế (trigger trên Seat) ----------
SELECT * FROM ScreeningRoom WHERE CinemaID = 1; -- phòng 1: Capacity 2
INSERT INTO Seat VALUES (1, 1, 'B', 1, 'Standard');                              -- [OK]
SELECT Capacity FROM ScreeningRoom WHERE CinemaID = 1 AND RoomNumber = 1; -- 3
DELETE FROM Seat WHERE CinemaID = 1 AND RoomNumber = 1 AND SeatRow = 'B';        -- [OK]
SELECT Capacity FROM ScreeningRoom WHERE CinemaID = 1 AND RoomNumber = 1; -- 2
-- [ERROR] A new screening room must have zero capacity
INSERT INTO ScreeningRoom VALUES (5, 1, 'Standard', 50);
-- [ERROR] Room capacity must equal its seat count
UPDATE ScreeningRoom SET Capacity = 100 WHERE CinemaID = 1 AND RoomNumber = 1;

-- ---------- 2.2.1 Lịch chiếu ----------
-- Ràng buộc: hai suất chiếu cùng phòng không được chồng giờ (giờ kết thúc = giờ bắt đầu
-- + thời lượng phim), và suất chiếu không được trước ngày khởi chiếu của phim.
-- Thao tác có thể vi phạm: INSERT/UPDATE Screening, UPDATE Movie (Duration, ReleaseDate).
SELECT s.RoomNumber, s.StartTime, m.Title, m.Duration,
       ADDTIME(s.StartTime, SEC_TO_TIME(m.Duration * 60)) AS EndTime
FROM Screening s JOIN Movie m ON m.MovieID = s.MovieID
WHERE s.CinemaID = 1 AND s.ScreenDate = @d ORDER BY s.RoomNumber, s.StartTime;

-- [OK] Suất 14:00 phòng 1 không trùng giờ với suất nào
INSERT INTO Screening VALUES (1, 1, @d, '14:00:00', 4, '2D');
-- [ERROR] Screening overlaps another screening in the same room   (suất 10:00 kéo dài đến 11:50)
INSERT INTO Screening VALUES (1, 1, @d, '10:30:00', 3, '2D');
-- [ERROR] Screening overlaps another screening in the same room   (dời suất 14:00 lên 11:00)
UPDATE Screening SET StartTime = '11:00:00'
WHERE CinemaID = 1 AND RoomNumber = 1 AND ScreenDate = @d AND StartTime = '14:00:00';
-- [OK] Thêm phim khởi chiếu sau 30 ngày
INSERT INTO Movie (MovieID, Title, Duration, ReleaseDate, AgeRating, Language)
VALUES (6, 'Coming Soon', 90, DATE_ADD(CURDATE(), INTERVAL 30 DAY), 'P', 'English');
-- [ERROR] Screening cannot start before the movie release date
INSERT INTO Screening VALUES (1, 1, @d, '20:00:00', 6, '2D');
-- [ERROR] Movie duration would cause existing screenings to overlap
UPDATE Movie SET Duration = 130 WHERE MovieID = 1;
-- [ERROR] Movie release date would invalidate an existing screening
UPDATE Movie SET ReleaseDate = DATE_ADD(CURDATE(), INTERVAL 10 DAY) WHERE MovieID = 1;
-- [ERROR] Actor date of birth cannot be in the future
INSERT INTO Actor (ActorName, DateOfBirth) VALUES ('Diễn Viên Tương Lai', DATE_ADD(CURDATE(), INTERVAL 1 YEAR));


-- demo_Hoang   (2.2.2 trigger thuộc tính dẫn xuất:

-- TotalAmount  = tiền vé + tiền sản phẩm − khuyến mãi (tính TRƯỚC)
-- EarnedPoints = FLOOR(TotalAmount / 10000), chỉ có khi booking có Payment Success
-- RewardPoints = cộng/trừ theo thay đổi của EarnedPoints (tính SAU CÙNG)
-- Thao tác ảnh hưởng: INSERT/UPDATE/DELETE Ticket, INSERT/UPDATE/DELETE OrderItem,
-- UPDATE Booking.PromotionID, UPDATE Payment.Status → Success.

-- Trạng thái ban đầu: booking 4 (khách 14, Holding, 1 vé 250.000)
SELECT BookingID, Status, PromotionID, TotalAmount, EarnedPoints FROM Booking WHERE BookingID = 4;
SELECT UserID, RewardPoints FROM Client WHERE UserID = 14; -- 0

-- Bước 1 [OK] Thêm 1 Coca (32.000) → TotalAmount = 282.000
INSERT INTO OrderItem (BookingID, ProductID, Quantity, UnitPrice) VALUES (4, 3, 1, 32000);
SELECT TotalAmount FROM Booking WHERE BookingID = 4;

-- Bước 2 [OK] Tăng lên 2 Coca → TotalAmount = 314.000
UPDATE OrderItem SET Quantity = 2 WHERE BookingID = 4 AND ProductID = 3;
SELECT TotalAmount FROM Booking WHERE BookingID = 4;

-- Bước 3 [OK] Áp mã STUDENT20 (giảm 20%) → TotalAmount = 251.200, EarnedPoints vẫn NULL (chưa trả tiền)
UPDATE Booking SET PromotionID = 2 WHERE BookingID = 4;
SELECT TotalAmount, EarnedPoints FROM Booking WHERE BookingID = 4;

-- Bước 4 [OK] Thanh toán thành công → EarnedPoints = 25, RewardPoints khách 14 = 25
UPDATE Payment SET Amount = 251200 WHERE PaymentID = 5;
UPDATE Payment SET Status = 'Success' WHERE PaymentID = 5;
UPDATE Booking SET Status = 'Paid' WHERE BookingID = 4;
SELECT BookingID, Status, TotalAmount, EarnedPoints FROM Booking WHERE BookingID = 4;
SELECT UserID, RewardPoints FROM Client WHERE UserID = 14;

-- Bước 5 [OK] Bớt 1 Coca sau khi đã thanh toán → TotalAmount 225.600, điểm tự trừ còn 22
UPDATE OrderItem SET Quantity = 1 WHERE BookingID = 4 AND ProductID = 3;
SELECT TotalAmount, EarnedPoints FROM Booking WHERE BookingID = 4;
SELECT UserID, RewardPoints FROM Client WHERE UserID = 14;

-- Khách 11 có 2 booking đã thanh toán (1 và 8) → RewardPoints = 16 + 30 = 46
SELECT b.ClientID, b.BookingID, b.TotalAmount, b.EarnedPoints, c.RewardPoints
FROM Booking b JOIN Client c ON c.UserID = b.ClientID WHERE b.ClientID = 11;

-- Module 3 
-- [ERROR] Promotion TET2026 is only valid from ... (mã đã hết hạn)
INSERT INTO Booking (ClientID, PromotionID, Channel) VALUES (13, 4, 'Online');
-- [ERROR] Promotion VIPONLY15 has reached its usage limit of 1 bookings
INSERT INTO Booking (ClientID, PromotionID, Channel) VALUES (13, 5, 'Online');
-- [ERROR] Seat A1 of room 1 is already taken for the screening at ... (ghế đã bán cho booking 1)
INSERT INTO Ticket (BookingID, TicketNo, CinemaID, RoomNumber, SeatRow, SeatNumber, ScreenDate, StartTime, Price)
VALUES (9, 2, 1, 1, 'A', 1, @d, '10:00:00', 90000);
-- [ERROR] This ticket was paid through ZaloPay and cannot be cancelled
UPDATE Ticket SET Status = 'Cancelled' WHERE BookingID = 4 AND TicketNo = 1;
-- [ERROR] Check constraint 'chk_payment_cash' is violated (tiền mặt không có đối tác)
INSERT INTO Payment (BookingID, Amount, Method, Partner) VALUES (9, 100000, 'Cash', 'MoMo');


-- demo_Tai   (2.3 P2 ReviewStatsByMovie, 2.4 F2 CheckCombo,
--             trigger combo và đánh giá Module 4)

--  2.3 P2 ReviewStatsByMovie(thể loại, từ ngày, số review tối thiểu) 
CALL ReviewStatsByMovie(NULL, NULL, 1);                                  -- mọi phim có ≥ 1 review
CALL ReviewStatsByMovie(NULL, NULL, 2);                                  -- chỉ phim có ≥ 2 review
CALL ReviewStatsByMovie(2, NULL, 1);                                     -- thể loại Comedy
CALL ReviewStatsByMovie(NULL, DATE_SUB(CURDATE(), INTERVAL 2 DAY), 1);   -- review trong 2 ngày gần đây

-- 2.4 F2 CheckCombo(booking) 
-- Dùng cursor duyệt các combo của booking, kiểm tra đủ số vé, đúng loại ghế và định dạng.
SELECT CheckCombo(8)   AS `Booking 8 (hop le)`;           -- OK
SELECT CheckCombo(9)   AS `Booking 9 (thieu ve)`;         -- require 2 ticket 2D Standard, has 1
SELECT CheckCombo(10)  AS `Booking 10 (sai dinh dang)`;   -- require 1 ticket 3D VIP, has 0
SELECT CheckCombo(11)  AS `Booking 11 (sai loai ghe)`;    -- require 2 ticket 2D Standard, has 0
SELECT CheckCombo(2)   AS `Booking 2 (khong dung combo)`; -- OK
SELECT CheckCombo(0)   AS `Ma khong hop le`;              -- BookingID must be a positive interger
SELECT CheckCombo(999) AS `Booking khong ton tai`;        -- Booking not exist

-- [ERROR] trg_booking_check_combo_bu: không cho chuyển sang Paid khi combo chưa đủ vé
UPDATE Booking SET Status = 'Paid' WHERE BookingID = 9;

-- Trigger combo 
-- [ERROR] DiscountPrice cannot be greater than the original Price
UPDATE Combo SET DiscountPrice = 999000 WHERE ProductID = 6;
-- [ERROR] Only products with ProductType SingleItem can be added to the SingleItem table
INSERT INTO SingleItem (ProductID, Category) VALUES (6, 'Snack');
-- [ERROR] A combo must include at least 1 food/drink item (cả câu bị hủy, không mất dòng nào)
DELETE FROM ComboDetail WHERE ComboID = 9;
-- [OK] Booking đặt từ 100 ngày trước (trước khi combo 6 bắt đầu)
INSERT INTO Booking (ClientID, BookingTime, Channel) VALUES (13, DATE_SUB(NOW(), INTERVAL 100 DAY), 'Online');
-- [ERROR] The combo is expired or not yet valid at booking time
INSERT INTO OrderItem (BookingID, ProductID, Quantity, UnitPrice) VALUES (LAST_INSERT_ID(), 6, 1, 265000);

-- Trigger đánh giá 
-- [OK] Đánh giá dịch vụ cho booking 8 (đã thanh toán, có vé ở rạp 1)
INSERT INTO Review (ClientID, BookingID, Comment, ReviewType) VALUES (11, 8, 'Nhân viên phục vụ nhanh.', 'Service');
INSERT INTO ServiceReview (ReviewID, CinemaID, Score) VALUES (LAST_INSERT_ID(), 1, 5);

-- Các câu lỗi bên dưới bọc trong transaction để dòng Review tạm không bị bỏ lại.
-- [ERROR] Booking already has a review (mỗi booking chỉ 1 đánh giá dịch vụ)
START TRANSACTION;
INSERT INTO Review (ClientID, BookingID, Comment, ReviewType) VALUES (11, 8, 'Lần hai.', 'Service');
INSERT INTO ServiceReview (ReviewID, CinemaID, Score) VALUES (LAST_INSERT_ID(), 1, 4);
ROLLBACK;

-- [ERROR] review already exists (khách 11 đã đánh giá phim 1)
START TRANSACTION;
INSERT INTO Review (ClientID, BookingID, Comment, ReviewType) VALUES (11, 8, 'Xem lại vẫn hay.', 'Movie');
INSERT INTO MovieReview (ReviewID, MovieID, Score) VALUES (LAST_INSERT_ID(), 1, 5);
ROLLBACK;

-- [ERROR] Booking mismatch the movie (booking 8 không có vé phim 3)
START TRANSACTION;
INSERT INTO Review (ClientID, BookingID, Comment, ReviewType) VALUES (11, 8, 'Sai phim.', 'Movie');
INSERT INTO MovieReview (ReviewID, MovieID, Score) VALUES (LAST_INSERT_ID(), 3, 4);
ROLLBACK;

-- [ERROR] Movie revieew can only be made after payment (booking 9 chưa thanh toán)
START TRANSACTION;
INSERT INTO Review (ClientID, BookingID, Comment, ReviewType) VALUES (14, 9, 'Chưa xem.', 'Movie');
INSERT INTO MovieReview (ReviewID, MovieID, Score) VALUES (LAST_INSERT_ID(), 2, 4);
ROLLBACK;

-- Booking 4 (khách 14, phim 5) đã được thanh toán ở demo_Hoang
-- [ERROR] Check constraint 'chk_mr_score' is violated (điểm phải từ 1 đến 5)
START TRANSACTION;
INSERT INTO Review (ClientID, BookingID, Comment, ReviewType) VALUES (14, 4, 'Điểm sai.', 'Movie');
INSERT INTO MovieReview (ReviewID, MovieID, Score) VALUES (LAST_INSERT_ID(), 5, 6);
ROLLBACK;

-- [OK] Đánh giá hợp lệ cho phim 5 → gọi lại P2 thấy phim 5 xuất hiện
INSERT INTO Review (ClientID, BookingID, Comment, ReviewType) VALUES (14, 4, 'Nhạc phim rất hay.', 'Movie');
INSERT INTO MovieReview (ReviewID, MovieID, Score) VALUES (LAST_INSERT_ID(), 5, 4);
CALL ReviewStatsByMovie(NULL, NULL, 1);
