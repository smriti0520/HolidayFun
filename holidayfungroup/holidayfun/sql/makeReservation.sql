USE HolidayFunDB;
GO

/* ========================================================
   - Creating TVP types
   - Creating stored procedure usp_makeReservation
   ========================================================= */

-- 1) Drop & recreate TVP types
IF TYPE_ID('dbo.TVP_ReservationItems') IS NOT NULL DROP TYPE dbo.TVP_ReservationItems;
GO
CREATE TYPE dbo.TVP_ReservationItems AS TABLE
(
    advertisedOfferingId INT NOT NULL,
    quantityBooked       INT NOT NULL,
    startDate            DATE NOT NULL,
    endDate              DATE NOT NULL
);
GO

IF TYPE_ID('dbo.TVP_Guests') IS NOT NULL DROP TYPE dbo.TVP_Guests;
GO
CREATE TYPE dbo.TVP_Guests AS TABLE
(
    name      NVARCHAR(100) NOT NULL,
    address   NVARCHAR(200) NOT NULL,
    contactNo NVARCHAR(30)  NOT NULL,
    email     NVARCHAR(120) NULL
);
GO

-- 2) Drop & recreate stored procedure
IF OBJECT_ID('dbo.usp_makeReservation', 'P') IS NOT NULL
    DROP PROCEDURE dbo.usp_makeReservation;
GO

CREATE PROCEDURE dbo.usp_makeReservation
    @customerName NVARCHAR(100),
    @address      NVARCHAR(200),
    @phone_no     NVARCHAR(30),
    @email        NVARCHAR(120),

    @items  dbo.TVP_ReservationItems READONLY,
    @guests dbo.TVP_Guests READONLY,

    @reservationId INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
           --Basic validation
       
        IF NOT EXISTS (SELECT 1 FROM @items)
            THROW 51000, 'Reservation must contain at least one booking item.', 1;

        IF EXISTS (SELECT 1 FROM @items WHERE quantityBooked <= 0)
            THROW 51001, 'QuantityBooked must be greater than 0.', 1;

        IF EXISTS (SELECT 1 FROM @items WHERE startDate > endDate)
            THROW 51002, 'StartDate must be <= EndDate for every booking item.', 1;

        BEGIN TRAN;
           --Update or Insert Customer by email
       
        DECLARE @customerId INT;

        SELECT @customerId = customerId
        FROM Customer
        WHERE email = @email;

        IF @customerId IS NULL
        BEGIN
            INSERT INTO Customer(name, address, phone_no, email)
            VALUES (@customerName, @address, @phone_no, @email);

            SET @customerId = SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            UPDATE Customer
            SET name = @customerName,
                address = @address,
                phone_no = @phone_no
            WHERE customerId = @customerId;
        END

    
           --Calculate total + deposit (25%)
         
        DECLARE @totalAmount DECIMAL(12,2);

        ;WITH X AS
        (
            SELECT i.advertisedOfferingId,
                   i.quantityBooked,
                   i.startDate,
                   i.endDate,
                   ao.advertisedPrice,
                   daysBooked =
                       CASE
                           WHEN DATEDIFF(DAY, i.startDate, i.endDate) = 0 THEN 1
                           ELSE DATEDIFF(DAY, i.startDate, i.endDate)
                       END
            FROM @items i
            JOIN AdvertisedOffering ao ON ao.advertisedOfferingId = i.advertisedOfferingId
            WHERE ao.status = 'Active'
        )
        SELECT @totalAmount = SUM(advertisedPrice * quantityBooked * daysBooked)
        FROM X;

        IF @totalAmount IS NULL
            THROW 51003, 'One or more advertisedOfferingId values are invalid or inactive.', 1;

        DECLARE @depositAmount DECIMAL(12,2) = ROUND(@totalAmount * 0.25, 2);

        
           --Creating Reservation
       
        DECLARE @reservationNumber NVARCHAR(30) =
            CONCAT('R', FORMAT(SYSDATETIME(), 'yyyyMMddHHmmss'), RIGHT(CONVERT(VARCHAR(10), ABS(CHECKSUM(NEWID()))), 3));

        INSERT INTO Reservation(customerId, reservationNumber, channel, status, totalAmountDue, depositAmountDue)
        VALUES (@customerId, @reservationNumber, 'Phone', 'Confirmed', @totalAmount, @depositAmount);

        SET @reservationId = SCOPE_IDENTITY();

       
           --Capacity check + facility allocation + insert bookings
           
        DECLARE @itemRow INT = 0;
        DECLARE @maxRow INT;

        DECLARE @Work TABLE
        (
            rowNo INT IDENTITY(1,1) PRIMARY KEY,
            advertisedOfferingId INT,
            quantityBooked INT,
            startDate DATE,
            endDate DATE
        );

        INSERT INTO @Work(advertisedOfferingId, quantityBooked, startDate, endDate)
        SELECT advertisedOfferingId, quantityBooked, startDate, endDate
        FROM @items;

        SELECT @maxRow = MAX(rowNo) FROM @Work;

        WHILE @itemRow < @maxRow
        BEGIN
            SET @itemRow += 1;

            DECLARE @aoId INT, @qty INT, @sDate DATE, @eDate DATE;
            SELECT @aoId = advertisedOfferingId, @qty = quantityBooked, @sDate = startDate, @eDate = endDate
            FROM @Work WHERE rowNo = @itemRow;

            /* Determine resortId for this offering via service item (or package items) */
            DECLARE @resortId INT;

            SELECT TOP 1 @resortId = si.resortId
            FROM AdvertisedOffering ao
            JOIN ServiceItem si ON si.serviceItemId = ao.serviceItemId
            WHERE ao.advertisedOfferingId = @aoId;

            IF @resortId IS NULL
            BEGIN
                SELECT TOP 1 @resortId = si.resortId
                FROM AdvertisedOffering ao
                JOIN PackageItem pi ON pi.packageId = ao.packageId
                JOIN ServiceItem si ON si.serviceItemId = pi.serviceItemId
                WHERE ao.advertisedOfferingId = @aoId;
            END

            IF @resortId IS NULL
                THROW 51004, 'Cannot determine resort for one of the booking items.', 1;

            /* Creating Booking */
            DECLARE @bookingId INT;

            INSERT INTO Booking(reservationId, advertisedOfferingId, quantityBooked, startDate, endDate, checkStatus)
            VALUES (@reservationId, @aoId, @qty, @sDate, @eDate, 'Booked');

            SET @bookingId = SCOPE_IDENTITY();

            /* Allocate facilities:
               - choose Available facilities in that resort
               - must not overlap existing FacilityBooking
               - allocate @qty facilities (simplified assumption: 1 facility per quantity unit)
            */
            DECLARE @startDT DATETIME2 = CAST(@sDate AS DATETIME2);
            DECLARE @endDT   DATETIME2 = DATEADD(DAY, 1, CAST(@eDate AS DATETIME2)); -- end exclusive

            ;WITH CandidateFacilities AS
            (
                SELECT f.facilityId
                FROM Facility f WITH (UPDLOCK, HOLDLOCK)
                WHERE f.resortId = @resortId
                  AND f.status = 'Available'
                  AND NOT EXISTS
                  (
                      SELECT 1
                      FROM FacilityBooking fb
                      WHERE fb.facilityId = f.facilityId
                        AND (@startDT < fb.endDateTime) AND (fb.startDateTime < @endDT)
                  )
            )
            SELECT TOP (@qty) facilityId
            INTO #ChosenFacilities
            FROM CandidateFacilities;

            IF (SELECT COUNT(*) FROM #ChosenFacilities) < @qty
            BEGIN
                DROP TABLE #ChosenFacilities;
                THROW 51010, 'Insufficient capacity: not enough facilities available for the requested period.', 1;
            END

            INSERT INTO FacilityBooking(bookingId, facilityId, startDateTime, endDateTime)
            SELECT @bookingId, facilityId, @startDT, @endDT
            FROM #ChosenFacilities;

            DROP TABLE #ChosenFacilities;

            --Insert Guests for this booking (if provided)       
  
            IF EXISTS (SELECT 1 FROM @guests)
            BEGIN
                INSERT INTO Guest(bookingId, name, address, contactNo, email)
                SELECT @bookingId, name, address, contactNo, email
                FROM @guests;
            END
        END

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;

        DECLARE @err NVARCHAR(4000) = ERROR_MESSAGE();
        THROW 52000, @err, 1;
    END CATCH
END;
GO