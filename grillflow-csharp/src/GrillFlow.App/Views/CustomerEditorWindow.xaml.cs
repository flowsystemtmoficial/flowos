using System.Windows;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Views;

/// <summary>Cadastro rápido de cliente, aberto quando a busca do Delivery não acha ninguém.</summary>
public partial class CustomerEditorWindow : Window
{
    public CustomerDraft? Result { get; private set; }

    public CustomerEditorWindow(string? prefillName, string? prefillPhone)
    {
        InitializeComponent();
        NameBox.Text = prefillName ?? "";
        PhoneBox.Text = prefillPhone ?? "";
        Loaded += (_, _) => (string.IsNullOrEmpty(NameBox.Text) ? NameBox : StreetBox).Focus();
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        var draft = new CustomerDraft(
            NameBox.Text.Trim(),
            PhoneBox.Text.Trim(),
            DocumentBox.Text.Trim(),
            EmailBox.Text.Trim(),
            StreetBox.Text.Trim(),
            NumberBox.Text.Trim(),
            ComplementBox.Text.Trim(),
            NeighborhoodBox.Text.Trim(),
            CityBox.Text.Trim(),
            ReferenceBox.Text.Trim());

        var error = draft.Validate();
        if (error != null)
        {
            ErrorText.Text = error;
            return;
        }

        Result = draft;
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
