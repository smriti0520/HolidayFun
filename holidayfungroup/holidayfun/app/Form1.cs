using System;
using System.Windows.Forms;

namespace HolidayFunReservationApp
{
    public partial class Form1 : Form
    {
        private TextBox txtName, txtAddress, txtPhone, txtEmail, txtOfferingId, txtQty;
        private DateTimePicker dpStart, dpEnd;
        private Button btnMake;

        public Form1()
        {
            InitializeComponent();
            BuildUi();
        }

        private void BuildUi()
        {
            Text = "HolidayFun Phone Reservation";
            Width = 360;
            Height = 460;

            txtName = new TextBox { Left = 20, Top = 20, Width = 300, PlaceholderText = "Customer name" };
            txtAddress = new TextBox { Left = 20, Top = 55, Width = 300, PlaceholderText = "Address" };
            txtPhone = new TextBox { Left = 20, Top = 90, Width = 300, PlaceholderText = "Phone" };
            txtEmail = new TextBox { Left = 20, Top = 125, Width = 300, PlaceholderText = "Email" };

            txtOfferingId = new TextBox { Left = 20, Top = 175, Width = 145, PlaceholderText = "OfferingId" };
            txtQty = new TextBox { Left = 175, Top = 175, Width = 145, PlaceholderText = "Qty" };

            dpStart = new DateTimePicker { Left = 20, Top = 215, Width = 300 };
            dpEnd = new DateTimePicker { Left = 20, Top = 250, Width = 300 };

            btnMake = new Button { Left = 20, Top = 305, Width = 300, Height = 35, Text = "Make Reservation (Phone)" };
            btnMake.Click += BtnMake_Click;

            Controls.AddRange(new Control[]
            {
                txtName, txtAddress, txtPhone, txtEmail,
                txtOfferingId, txtQty, dpStart, dpEnd,
                btnMake
            });
        }

        private async void BtnMake_Click(object? sender, EventArgs e)
        {
            try
            {
                int offeringId = int.Parse(txtOfferingId.Text);
                int qty = int.Parse(txtQty.Text);

                var db = new HolidayFunDbContext();
                var svc = new ReservationService(db);

                var itemsTvp = ReservationService.BuildItemsTvp(offeringId, qty, dpStart.Value, dpEnd.Value);
                var guestsTvp = ReservationService.BuildEmptyGuestsTvp();

                int reservationId = await svc.MakeReservationAsync(
                    txtName.Text, txtAddress.Text, txtPhone.Text, txtEmail.Text,
                    itemsTvp, guestsTvp);

                MessageBox.Show($"Reservation created successfully. ID = {reservationId}");
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message, "Reservation failed");
            }
        }
    }
}