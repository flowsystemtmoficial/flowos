using System.Windows;
using GrillFlow.Core.Models;

namespace GrillFlow.App.Views;

/// <summary>Novo endereço de um cliente já cadastrado.</summary>
public partial class AddressEditorWindow : Window
{
    public CustomerAddress? Result { get; private set; }

    public AddressEditorWindow(string? customerName = null)
    {
        InitializeComponent();
        if (!string.IsNullOrWhiteSpace(customerName)) TitleText.Text = $"Novo endereço — {customerName}";
        Loaded += (_, _) => StreetBox.Focus();
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        var address = new CustomerAddress
        {
            Street = StreetBox.Text.Trim(),
            Number = NumberBox.Text.Trim(),
            Complement = ComplementBox.Text.Trim(),
            Neighborhood = NeighborhoodBox.Text.Trim(),
            City = CityBox.Text.Trim(),
            Reference = ReferenceBox.Text.Trim(),
        };

        var error = address.Validate();
        if (error != null)
        {
            ErrorText.Text = error;
            return;
        }

        Result = address;
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
