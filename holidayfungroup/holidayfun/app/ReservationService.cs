using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using System.Data;

namespace HolidayFunReservationApp
{
    public class ReservationService
    {
        private readonly HolidayFunDbContext _db;
        public ReservationService(HolidayFunDbContext db) => _db = db;

        public async Task<int> MakeReservationAsync(
            string customerName, string address, string phoneNo, string email,
            DataTable itemsTvp, DataTable guestsTvp)
        {
            var outResId = new SqlParameter("@reservationId", SqlDbType.Int)
            {
                Direction = ParameterDirection.Output
            };

            var pItems = new SqlParameter("@items", SqlDbType.Structured)
            {
                TypeName = "dbo.TVP_ReservationItems",
                Value = itemsTvp
            };

            var pGuests = new SqlParameter("@guests", SqlDbType.Structured)
            {
                TypeName = "dbo.TVP_Guests",
                Value = guestsTvp
            };

            await _db.Database.ExecuteSqlRawAsync(
                @"EXEC dbo.usp_makeReservation
                    @customerName={0},
                    @address={1},
                    @phone_no={2},
                    @email={3},
                    @items=@items,
                    @guests=@guests,
                    @reservationId=@reservationId OUTPUT",
                customerName, address, phoneNo, email,
                pItems, pGuests, outResId);

            return (int)outResId.Value;
        }

        public static DataTable BuildItemsTvp(int offeringId, int qty, DateTime start, DateTime end)
        {
            var dt = new DataTable();
            dt.Columns.Add("advertisedOfferingId", typeof(int));
            dt.Columns.Add("quantityBooked", typeof(int));
            dt.Columns.Add("startDate", typeof(DateTime));
            dt.Columns.Add("endDate", typeof(DateTime));
            dt.Rows.Add(offeringId, qty, start.Date, end.Date);
            return dt;
        }

        public static DataTable BuildEmptyGuestsTvp()
        {
            var dt = new DataTable();
            dt.Columns.Add("name", typeof(string));
            dt.Columns.Add("address", typeof(string));
            dt.Columns.Add("contactNo", typeof(string));
            dt.Columns.Add("email", typeof(string));
            return dt;
        }
    }
}