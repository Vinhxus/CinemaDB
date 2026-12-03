CREATE DATABASE IF NOT EXISTS CinemaBookingDB;
USE CinemaBookingDB;
CREATE TABLE Product (
    ProductID    VARCHAR(20)   PRIMARY KEY,
    ProductName  VARCHAR(100)  NOT NULL,
    Description  VARCHAR(255),
    Price        DECIMAL(10,2) NOT NULL,
    ImageURL     VARCHAR(255),
    ProductType  VARCHAR(20)   NOT NULL,
    CONSTRAINT CK_Product_Price CHECK (Price >= 0),
    CONSTRAINT CK_Product_Type  CHECK (ProductType IN ('Combo', 'SingleItem'))
);

CREATE TABLE SingleItem (
    ProductID    VARCHAR(20)  PRIMARY KEY,
    Category     VARCHAR(50)  NOT NULL,
    Size         VARCHAR(20)  NOT NULL,
    Flavor       VARCHAR(50),
    CONSTRAINT FK_SingleItem_Product FOREIGN KEY (ProductID) REFERENCES Product(ProductID)
);

CREATE TABLE Combo (
    ProductID     VARCHAR(20)   PRIMARY KEY,
    StartDate     DATE          NOT NULL,
    EndDate       DATE          NOT NULL,
    DiscountPrice DECIMAL(10,2) NOT NULL,
    TicketCount   INT           NULL, -- NULL nếu combo chỉ có bắp nước
    SeatType      VARCHAR(20)   NULL,
    Format        VARCHAR(10)   NULL,
    CONSTRAINT FK_Combo_Product     FOREIGN KEY (ProductID) REFERENCES Product(ProductID),
    CONSTRAINT CK_Combo_Price       CHECK (DiscountPrice >= 0),
    CONSTRAINT CK_Combo_Date        CHECK (StartDate <= EndDate),
    CONSTRAINT CK_Combo_TicketCount CHECK (TicketCount IS NULL OR TicketCount > 0),
    CONSTRAINT CK_Combo_SeatType    CHECK (SeatType IS NULL OR SeatType IN ('Standard', 'VIP', 'Couple')),
    CONSTRAINT CK_Combo_Format      CHECK (Format IS NULL OR Format IN ('2D', '3D'))
);

CREATE TABLE ComboDetail (
    ComboID      VARCHAR(20) NOT NULL,
    SingleItemID VARCHAR(20) NOT NULL,
    Quantity     INT         NOT NULL,
    PRIMARY KEY (ComboID, SingleItemID),
    CONSTRAINT FK_ComboDetail_Combo      FOREIGN KEY (ComboID)      REFERENCES Combo(ProductID),
    CONSTRAINT FK_ComboDetail_SingleItem FOREIGN KEY (SingleItemID) REFERENCES SingleItem(ProductID),
    CONSTRAINT CK_ComboDetail_Quantity   CHECK (Quantity > 0)
);

CREATE TABLE Order_Item (
    BookingID    VARCHAR(20)   NOT NULL,
    ProductID    VARCHAR(20)   NOT NULL,
    Quantity     INT           NOT NULL,
    UnitPrice    DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (BookingID, ProductID),
    CONSTRAINT FK_OrderItem_Booking   FOREIGN KEY (BookingID) REFERENCES Booking(BookingID),
    CONSTRAINT FK_OrderItem_Product   FOREIGN KEY (ProductID) REFERENCES Product(ProductID),
    CONSTRAINT CK_OrderItem_Quantity  CHECK (Quantity > 0),
    CONSTRAINT CK_OrderItem_UnitPrice CHECK (UnitPrice >= 0)
);

CREATE TABLE Review (
    ReviewID     VARCHAR(20)  PRIMARY KEY,
    ClientID     VARCHAR(20)  NOT NULL,
    BookingID    VARCHAR(20)  NOT NULL,
    Comment      VARCHAR(500),
    CreatedAt    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ReviewType   VARCHAR(20)  NOT NULL,
    CONSTRAINT FK_Review_Client  FOREIGN KEY (ClientID)  REFERENCES Client(ClientID),
    CONSTRAINT FK_Review_Booking FOREIGN KEY (BookingID) REFERENCES Booking(BookingID),
    CONSTRAINT CK_Review_Type    CHECK (ReviewType IN ('MovieReview', 'ServiceReview'))
);

CREATE TABLE MovieReview (
    ReviewID     VARCHAR(20) PRIMARY KEY,
    MovieID      VARCHAR(20) NOT NULL,
    Score        INT         NOT NULL,
    LikeCount    INT         NOT NULL DEFAULT 0,
    CONSTRAINT FK_MovieReview_Review FOREIGN KEY (ReviewID) REFERENCES Review(ReviewID),
    CONSTRAINT FK_MovieReview_Movie  FOREIGN KEY (MovieID)  REFERENCES Movie(MovieID),
    CONSTRAINT CK_MovieReview_Score  CHECK (Score BETWEEN 1 AND 5),
    CONSTRAINT CK_MovieReview_Likes  CHECK (LikeCount >= 0)
);

CREATE TABLE ServiceReview (
    ReviewID     VARCHAR(20) PRIMARY KEY,
    CinemaID     VARCHAR(20) NOT NULL,
    Score        INT         NOT NULL,
    Status       VARCHAR(20) NOT NULL DEFAULT 'Pending',
    CONSTRAINT FK_ServiceReview_Review FOREIGN KEY (ReviewID) REFERENCES Review(ReviewID),
    CONSTRAINT FK_ServiceReview_Cinema FOREIGN KEY (CinemaID) REFERENCES Cinema(CinemaID),
    CONSTRAINT CK_ServiceReview_Score  CHECK (Score BETWEEN 1 AND 5),
    CONSTRAINT CK_ServiceReview_Status CHECK (Status IN ('Pending', 'Published', 'Hidden'))
);