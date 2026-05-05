-- 1) Create/reset database
IF DB_ID('HolidayFunDB') IS NOT NULL
BEGIN
    ALTER DATABASE HolidayFunDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE HolidayFunDB;
END
GO

CREATE DATABASE HolidayFunDB;
GO

USE HolidayFunDB;
GO


-- Resorts
CREATE TABLE Resort (
    resortId     INT IDENTITY(1,1) PRIMARY KEY,
    name         NVARCHAR(120) NOT NULL,
    address      NVARCHAR(200) NOT NULL,
    country      NVARCHAR(60)  NOT NULL,
    phone_no     NVARCHAR(30)  NOT NULL,
    email        NVARCHAR(120) NOT NULL,
    description  NVARCHAR(400) NULL,
    CONSTRAINT uqResortEmail UNIQUE (email)
);
GO

-- FacilityTypes
CREATE TABLE FacilityType (
    facilityTypeId INT IDENTITY(1,1) PRIMARY KEY,
    name           NVARCHAR(100) NOT NULL,
    description    NVARCHAR(300) NULL,
    capacity       INT NOT NULL,
    CONSTRAINT ckFacilityTypeCapacity CHECK (capacity > 0)
);
GO

-- Facilities
CREATE TABLE Facility (
    facilityId     INT IDENTITY(1,1) PRIMARY KEY,
    resortId       INT NOT NULL,
    facilityTypeId INT NOT NULL,
    name           NVARCHAR(120) NOT NULL,
    description    NVARCHAR(300) NULL,
    status         NVARCHAR(30)  NOT NULL,
    CONSTRAINT ckFacilityStatus CHECK (status IN ('Available','Maintenance','Closed')),
    CONSTRAINT fkFacilityResort FOREIGN KEY (resortId)
        REFERENCES Resort(resortId) ON DELETE CASCADE,
    CONSTRAINT fkFacilityType FOREIGN KEY (facilityTypeId)
        REFERENCES FacilityType(facilityTypeId) ON DELETE CASCADE
);
GO

-- ServiceCategories
CREATE TABLE ServiceCategory (
    serviceCategoryCode NVARCHAR(20) PRIMARY KEY,
    name                NVARCHAR(100) NOT NULL,
    description         NVARCHAR(300) NULL,
    serviceType         NVARCHAR(60)  NOT NULL
);
GO

-- ServiceItems
CREATE TABLE ServiceItem (
    serviceItemId       INT IDENTITY(1,1) PRIMARY KEY,
    resortId            INT NOT NULL,
    serviceCategoryCode NVARCHAR(20) NOT NULL,
    name                NVARCHAR(120) NOT NULL,
    description         NVARCHAR(400) NULL,
    restrictions        NVARCHAR(300) NULL,
    status              NVARCHAR(30)  NOT NULL,
    availableTimes      NVARCHAR(120) NULL,
    baseCost            DECIMAL(10,2) NOT NULL,
    baseCurrency        CHAR(3) NOT NULL,
    capacity            INT NOT NULL,
    CONSTRAINT ckServiceItemStatus CHECK (status IN ('Active','Inactive')),
    CONSTRAINT ckServiceItemBaseCost CHECK (baseCost >= 0),
    CONSTRAINT ckServiceItemCurrency CHECK (LEN(baseCurrency) = 3),
    CONSTRAINT ckServiceItemCapacity CHECK (capacity > 0),
    CONSTRAINT fkServiceItemResort FOREIGN KEY (resortId)
        REFERENCES Resort(resortId) ON DELETE CASCADE,
    CONSTRAINT fkServiceItemCategory FOREIGN KEY (serviceCategoryCode)
        REFERENCES ServiceCategory(serviceCategoryCode) ON DELETE CASCADE
);
GO

-- Packages
CREATE TABLE Package (
    packageId    INT IDENTITY(1,1) PRIMARY KEY,
    name         NVARCHAR(120) NOT NULL,
    description  NVARCHAR(400) NULL
);
GO

-- PackageItems (normalising)
CREATE TABLE PackageItem (
    packageId     INT NOT NULL,
    serviceItemId INT NOT NULL,
    CONSTRAINT pkPackageItem PRIMARY KEY (packageId, serviceItemId),
    CONSTRAINT fkPackageItemPackage FOREIGN KEY (packageId)
        REFERENCES Package(packageId) ON DELETE CASCADE,
    CONSTRAINT fkPackageItemServiceItem FOREIGN KEY (serviceItemId)
        REFERENCES ServiceItem(serviceItemId) ON DELETE CASCADE
);
GO

-- Employees
CREATE TABLE Employee (
    employeeId  INT IDENTITY(1,1) PRIMARY KEY,
    resortId    INT NOT NULL,
    name        NVARCHAR(100) NOT NULL,
    role        NVARCHAR(60)  NOT NULL,
    department  NVARCHAR(60)  NULL,
    CONSTRAINT fkEmployeeResort FOREIGN KEY (resortId)
        REFERENCES Resort(resortId) ON DELETE CASCADE
);
GO

--ADVERTISED OFFERINGS
  
CREATE TABLE AdvertisedOffering (
    advertisedOfferingId INT IDENTITY(1,1) PRIMARY KEY,
    employeeId           INT NOT NULL,
    name                 NVARCHAR(150) NOT NULL,
    description          NVARCHAR(400) NULL,
    startDate            DATE NOT NULL,
    endDate              DATE NOT NULL,
    advertisedPrice      DECIMAL(12,2) NOT NULL,
    advertisedCurrency   CHAR(3) NOT NULL,
    inclusions           NVARCHAR(400) NULL,
    exclusions           NVARCHAR(400) NULL,
    status               NVARCHAR(30)  NOT NULL,
    gracePeriodDays      INT NOT NULL,
    packageId            INT NULL,
    serviceItemId        INT NULL,

    CONSTRAINT ckOfferDates CHECK (startDate <= endDate),
    CONSTRAINT ckOfferPrice CHECK (advertisedPrice >= 0),
    CONSTRAINT ckOfferCurrency CHECK (LEN(advertisedCurrency)=3),
    CONSTRAINT ckOfferStatus CHECK (status IN ('Active','Inactive')),
    CONSTRAINT ckOfferGrace CHECK (gracePeriodDays >= 0),
    CONSTRAINT ckOfferHasTarget CHECK (packageId IS NOT NULL OR serviceItemId IS NOT NULL),

    CONSTRAINT fkOfferEmployee FOREIGN KEY (employeeId)
        REFERENCES Employee(employeeId),
    CONSTRAINT fkOfferPackage FOREIGN KEY (packageId)
        REFERENCES Package(packageId),
    CONSTRAINT fkOfferServiceItem FOREIGN KEY (serviceItemId)
        REFERENCES ServiceItem(serviceItemId)
);
GO

-- Customers
CREATE TABLE Customer (
    customerId INT IDENTITY(1,1) PRIMARY KEY,
    name       NVARCHAR(100) NOT NULL,
    address    NVARCHAR(200) NOT NULL,
    phone_no   NVARCHAR(30)  NOT NULL,
    email      NVARCHAR(120) NOT NULL,
    CONSTRAINT uqCustomerEmail UNIQUE (email)
);
GO

-- Reservations
CREATE TABLE Reservation (
    reservationId     INT IDENTITY(1,1) PRIMARY KEY,
    customerId        INT NOT NULL,
    reservationNumber NVARCHAR(30) NOT NULL,
    reservationDate   DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    channel           NVARCHAR(20) NOT NULL,
    status            NVARCHAR(30) NOT NULL,
    totalAmountDue    DECIMAL(12,2) NOT NULL,
    depositAmountDue  DECIMAL(12,2) NOT NULL,

    CONSTRAINT uqReservationNumber UNIQUE (reservationNumber),
    CONSTRAINT ckReservationChannel CHECK (channel IN ('Online','Phone','InPerson')),
    CONSTRAINT ckReservationStatus CHECK (status IN ('Pending','Confirmed','Cancelled','Completed')),
    CONSTRAINT ckReservationAmounts CHECK (totalAmountDue >= 0 AND depositAmountDue >= 0),

    CONSTRAINT fkReservationCustomer FOREIGN KEY (customerId)
        REFERENCES Customer(customerId) ON DELETE CASCADE
);
GO

-- Bookings
CREATE TABLE Booking (
    bookingId            INT IDENTITY(1,1) PRIMARY KEY,
    reservationId        INT NOT NULL,
    advertisedOfferingId INT NOT NULL,
    quantityBooked       INT NOT NULL,
    startDate            DATE NOT NULL,
    endDate              DATE NOT NULL,
    checkStatus          NVARCHAR(30) NOT NULL,

    CONSTRAINT ckBookingQty CHECK (quantityBooked > 0),
    CONSTRAINT ckBookingDates CHECK (startDate <= endDate),
    CONSTRAINT ckBookingStatus CHECK (checkStatus IN ('Booked','CheckedIn','CheckedOut','Cancelled')),

    CONSTRAINT fkBookingReservation FOREIGN KEY (reservationId)
        REFERENCES Reservation(reservationId) ON DELETE CASCADE,
    CONSTRAINT fkBookingOffering FOREIGN KEY (advertisedOfferingId)
        REFERENCES AdvertisedOffering(advertisedOfferingId)
);
GO

-- FacilityBookings 
CREATE TABLE FacilityBooking (
    facilityBookingId INT IDENTITY(1,1) PRIMARY KEY,
    bookingId         INT NOT NULL,
    facilityId        INT NOT NULL,
    startDateTime     DATETIME2 NOT NULL,
    endDateTime       DATETIME2 NOT NULL,

    CONSTRAINT ckFacilityBookingTime CHECK (startDateTime < endDateTime),

    CONSTRAINT fkFacilityBookingBooking FOREIGN KEY (bookingId)
        REFERENCES Booking(bookingId) ON DELETE CASCADE,
    CONSTRAINT fkFacilityBookingFacility FOREIGN KEY (facilityId)
        REFERENCES Facility(facilityId)
);
GO

-- Guests
CREATE TABLE Guest (
    guestId    INT IDENTITY(1,1) PRIMARY KEY,
    bookingId  INT NOT NULL,
    name       NVARCHAR(100) NOT NULL,
    address    NVARCHAR(200) NOT NULL,
    contactNo  NVARCHAR(30)  NOT NULL,
    email      NVARCHAR(120) NULL,

    CONSTRAINT fkGuestBooking FOREIGN KEY (bookingId)
        REFERENCES Booking(bookingId) ON DELETE CASCADE
);
GO

-- Charges (extra usage under booking)
CREATE TABLE Charge (
    chargeId       INT IDENTITY(1,1) PRIMARY KEY,
    bookingId      INT NOT NULL,
    description    NVARCHAR(200) NOT NULL,
    amount         DECIMAL(12,2) NOT NULL,
    chargeDateTime DATETIME2 NOT NULL,
    serviceItemId  INT NULL,

    CONSTRAINT ckChargeAmount CHECK (amount >= 0),

    CONSTRAINT fkChargeBooking FOREIGN KEY (bookingId)
        REFERENCES Booking(bookingId) ON DELETE CASCADE,
    CONSTRAINT fkChargeServiceItem FOREIGN KEY (serviceItemId)
        REFERENCES ServiceItem(serviceItemId)
);
GO

-- Payments
CREATE TABLE Payment (
    paymentId       INT IDENTITY(1,1) PRIMARY KEY,
    reservationId   INT NOT NULL,
    amount          DECIMAL(12,2) NOT NULL,
    currency        CHAR(3) NOT NULL,
    paymentDateTime DATETIME2 NOT NULL,
    method          NVARCHAR(30) NOT NULL,

    CONSTRAINT ckPaymentAmount CHECK (amount >= 0),
    CONSTRAINT ckPaymentCurrency CHECK (LEN(currency)=3),
    CONSTRAINT ckPaymentMethod CHECK (method IN ('Credit','Debit','Cash','Transfer')),

    CONSTRAINT fkPaymentReservation FOREIGN KEY (reservationId)
        REFERENCES Reservation(reservationId) ON DELETE CASCADE
);
GO

-- Discounts (authorised by employee, attached to reservation)
CREATE TABLE Discount (
    discountId     INT IDENTITY(1,1) PRIMARY KEY,
    reservationId  INT NOT NULL,
    employeeId     INT NOT NULL,
    discountAmount DECIMAL(12,2) NOT NULL,

    CONSTRAINT ckDiscountAmount CHECK (discountAmount >= 0),

    CONSTRAINT fkDiscountReservation FOREIGN KEY (reservationId)
        REFERENCES Reservation(reservationId) ON DELETE CASCADE,
    CONSTRAINT fkDiscountEmployee FOREIGN KEY (employeeId)
        REFERENCES Employee(employeeId)
);
GO

-- Cancellations (record penalty + who processed)
CREATE TABLE Cancellation (
    cancellationId      INT IDENTITY(1,1) PRIMARY KEY,
    reservationId       INT NOT NULL,
    employeeId          INT NOT NULL,
    cancellationDateTime DATETIME2 NOT NULL,
    penaltyAmount       DECIMAL(12,2) NOT NULL,

    CONSTRAINT ckCancellationPenalty CHECK (penaltyAmount >= 0),

    CONSTRAINT fkCancellationReservation FOREIGN KEY (reservationId)
        REFERENCES Reservation(reservationId) ON DELETE CASCADE,
    CONSTRAINT fkCancellationEmployee FOREIGN KEY (employeeId)
        REFERENCES Employee(employeeId)
);
GO

--SAMPLE DATA    

-- Resorts
INSERT INTO Resort(name, address, country, phone_no, email, description)
VALUES
('Resort Paradise', '1 Beach Rd, Gold Coast', 'Australia', '+61 7 0000 0000', 'paradise@holidayfun.com', 'Beachfront resort'),
('Mountain Escape', '99 Alpine Way, Manali', 'India', '+91 11 1111 1111', 'escape@holidayfun.com', 'Mountain view resort');

-- FacilityTypes
INSERT INTO FacilityType(name, description, capacity)
VALUES
('Standard Room', 'Standard room for 2 guests', 2),
('Restaurant', 'Dining area', 80),
('Conference Hall', 'Event venue', 200);

-- Facilities (Resort 1)
INSERT INTO Facility(resortId, facilityTypeId, name, description, status)
VALUES
(1, 1, 'Room 101', 'Standard room - level 1', 'Available'),
(1, 1, 'Room 102', 'Standard room - level 1', 'Available'),
(1, 2, 'Main Restaurant', 'Buffet restaurant', 'Available'),
(1, 3, 'Ocean Hall', 'Conference hall with ocean view', 'Available');

-- ServiceCategories
INSERT INTO ServiceCategory(serviceCategoryCode, name, description, serviceType)
VALUES
('ACCOM', 'Accommodation', 'Room stays', 'Stay'),
('FOOD',  'Food & Meals', 'Meals and dining', 'Meal'),
('EVENT', 'Event Venues', 'Venue hire', 'Venue');

-- ServiceItems (Resort 1)
INSERT INTO ServiceItem(resortId, serviceCategoryCode, name, description, restrictions, status, availableTimes, baseCost, baseCurrency, capacity)
VALUES
(1, 'ACCOM', 'Standard Room Night', '1 night stay in standard room', NULL, 'Active', 'Daily', 90.00, 'AUD', 2),
(1, 'FOOD',  'Buffet Breakfast', 'Breakfast buffet', NULL, 'Active', '06:00-10:00', 12.00, 'AUD', 80),
(1, 'FOOD',  'Buffet Dinner', 'Dinner buffet', NULL, 'Active', '18:00-22:00', 25.00, 'AUD', 80),
(1, 'EVENT', 'Conference Hall Hire', 'Half-day hall hire', NULL, 'Active', '09:00-13:00', 200.00, 'AUD', 200);

-- Package
INSERT INTO Package(name, description)
VALUES ('Half-board Package', 'Standard room + breakfast');

-- PackageItem
INSERT INTO PackageItem(packageId, serviceItemId)
VALUES (1, 1), (1, 2);

-- Employees
INSERT INTO Employee(resortId, name, role, department)
VALUES
(1, 'Alice Manager', 'Manager', 'FrontOffice'),
(1, 'Ben Reception', 'FrontDesk', 'FrontOffice');

-- AdvertisedOfferings (one service offer + one package offer)
INSERT INTO AdvertisedOffering(employeeId, name, description, startDate, endDate, advertisedPrice, advertisedCurrency, inclusions, exclusions, status, gracePeriodDays, packageId, serviceItemId)
VALUES
(1, 'Buffet Dinner Promo', 'Dinner promo', '2026-02-01', '2026-03-31', 45.00, 'AUD', 'Dinner buffet', 'Drinks', 'Active', 3, NULL, 3),
(1, '7 Nights Half-board Deal', 'Package promo', '2026-02-01', '2026-06-30', 888.00, 'AUD', 'Room + breakfast', 'Dinner', 'Active', 7, 1, NULL);

-- Customer
INSERT INTO Customer(name, address, phone_no, email)
VALUES ('John Smith', '10 King St, Newcastle', '0400 000 000', 'john.smith@email.com');

-- Reservation (note: Section 4 will use 25%, this is just sample data)
INSERT INTO Reservation(customerId, reservationNumber, channel, status, totalAmountDue, depositAmountDue)
VALUES (1, 'R000001', 'Online', 'Confirmed', 888.00, 222.00);

-- Booking (book package offer)
INSERT INTO Booking(reservationId, advertisedOfferingId, quantityBooked, startDate, endDate, checkStatus)
VALUES (1, 2, 1, '2026-03-01', '2026-03-08', 'Booked');

-- FacilityBooking (reserve Room 101)
INSERT INTO FacilityBooking(bookingId, facilityId, startDateTime, endDateTime)
VALUES (1, 1, '2026-03-01T14:00:00', '2026-03-08T10:00:00');

-- Guests (per booking)
INSERT INTO Guest(bookingId, name, address, contactNo, email)
VALUES
(1, 'John Smith', '10 King St, Newcastle', '0400 000 000', 'john.smith@email.com'),
(1, 'Mary Smith', '10 King St, Newcastle', '0400 000 001', 'mary.smith@email.com');

-- Charge (bar drink under booking)
INSERT INTO Charge(bookingId, description, amount, chargeDateTime, serviceItemId)
VALUES (1, 'Bar drink (not included)', 12.50, '2026-03-03T20:15:00', NULL);

-- Payments (deposit + final)
INSERT INTO Payment(reservationId, amount, currency, paymentDateTime, method)
VALUES
(1, 222.00, 'AUD', '2026-02-20T09:00:00', 'Credit'),
(1, 678.50, 'AUD', '2026-03-08T10:30:00', 'Credit');

PRINT 'CreateDB.sql executed successfully.';
GO