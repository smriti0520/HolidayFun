using Microsoft.EntityFrameworkCore;

namespace HolidayFunReservationApp
{
    public class HolidayFunDbContext : DbContext
    {
        public HolidayFunDbContext() { }

        protected override void OnConfiguring(DbContextOptionsBuilder optionsBuilder)
        {
            if (!optionsBuilder.IsConfigured)
            {
                optionsBuilder.UseSqlServer(
                    "Server=LENOVOLOQ;Database=HolidayFunDB;Trusted_Connection=True;TrustServerCertificate=True;");
            }
        }
    }
}