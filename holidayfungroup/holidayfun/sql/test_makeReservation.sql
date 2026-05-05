USE HolidayFunDB;
GO

/* =========================================================
   SECTION 4 - test_makeReservation.sql
   - Valid test
   - Invalid date test
   - Capacity/availability failure test
   ========================================================= */

-- Test 1: Valid reservation
DECLARE @items dbo.TVP_ReservationItems;
INSERT INTO @items(advertisedOfferingId, quantityBooked, startDate, endDate)
VALUES (2, 1, '2026-04-01', '2026-04-05');  -- adjust ID if needed

DECLARE @guests dbo.TVP_Guests;
INSERT INTO @guests(name, address, contactNo, email)
VALUES ('Guest One', '1 Test St', '0400000001', 'g1@test.com');

DECLARE @newReservationId INT;

EXEC dbo.usp_makeReservation
    @customerName = 'Phone Customer',
    @address      = '99 Example Rd',
    @phone_no     = '0412345678',
    @email        = 'phonecustomer@test.com',
    @items        = @items,
    @guests       = @guests,
    @reservationId = @newReservationId OUTPUT;

SELECT @newReservationId AS CreatedReservationId;
SELECT * FROM Reservation WHERE reservationId = @newReservationId;
SELECT * FROM Booking WHERE reservationId = @newReservationId;
SELECT * FROM FacilityBooking WHERE bookingId IN (SELECT bookingId FROM Booking WHERE reservationId = @newReservationId);
SELECT * FROM Guest WHERE bookingId IN (SELECT bookingId FROM Booking WHERE reservationId = @newReservationId);
GO

-- Test 2: Invalid dates (should error + rollback)
BEGIN TRY
    DECLARE @itemsBad dbo.TVP_ReservationItems;
    INSERT INTO @itemsBad VALUES (2, 1, '2026-04-10', '2026-04-01');

    DECLARE @guestsBad dbo.TVP_Guests;
    DECLARE @ridBad INT;

    EXEC dbo.usp_makeReservation
        'Bad Dates', 'Somewhere', '0400', 'baddates@test.com',
        @itemsBad, @guestsBad, @ridBad OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'EXPECTED ERROR' AS Tag, ERROR_MESSAGE() AS Msg;
END CATCH;
GO

-- Test 3: Capacity failure (request too many facilities)
BEGIN TRY
    DECLARE @itemsCap dbo.TVP_ReservationItems;
    INSERT INTO @itemsCap VALUES (2, 999, '2026-04-01', '2026-04-05');

    DECLARE @guestsCap dbo.TVP_Guests;
    DECLARE @ridCap INT;

    EXEC dbo.usp_makeReservation
        'Overbook', 'Nowhere', '0400', 'overbook@test.com',
        @itemsCap, @guestsCap, @ridCap OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'EXPECTED CAPACITY ERROR' AS Tag, ERROR_MESSAGE() AS Msg;
END CATCH;
GO