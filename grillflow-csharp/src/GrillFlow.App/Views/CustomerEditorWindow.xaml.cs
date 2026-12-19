using System.Windows;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Views;

/// <summary>
/// Cadastro de cliente do Delivery. Sem <c>existing</c>: cliente novo, com o primeiro endereço.
/// Com <c>existing</c>: edição dos dados pessoais e da observação (endereços ficam como estão).
/// </summary>
public partial class CustomerEditorWindow : Window
{
    private readonly CustomerDraft? _existing;

    public CustomerDraft? Result { get; private set; }

    public CustomerEditorWindow(CustomerDraft? existing, string? prefillName, string? prefillPhone)
    {
        InitializeComponent();
        _existing = existing;

        if (existing != null)
        {
            Title = "Editar cliente";
            TitleText.Text = "Editar cliente";
            NameBox.Text = existing.Name;
            PhoneBox.Text = existing.Phone;
            EmailBox.Text = existing.Email ?? "";
            DocumentBox.Text = existing.Document ?? "";
            NotesBox.Text = existing.Notes ?? "";
            foreach (var panel in new UIElement[] { StreetPanel, NumberPanel, ComplementPanel, NeighborhoodPanel, CityPanel, ReferencePanel })
                panel.Visibility = Visibility.Collapsed;
        }
        else
        {
            NameBox.Text = prefillName ?? "";
            PhoneBox.Text = prefillPhone ?? "";
        }

        Loaded += (_, _) => (string.IsNullOrEmpty(NameBox.Text) ? NameBox : _existing != null ? NotesBox : StreetBox).Focus();
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        IReadOnlyList<CustomerAddress> addresses = _existing?.AddressList ?? [];
        if (_existing == null)
        {
            addresses =
            [
                new CustomerAddress
                {
                    Street = StreetBox.Text.Trim(),
                    Number = NumberBox.Text.Trim(),
                    Complement = ComplementBox.Text.Trim(),
                    Neighborhood = NeighborhoodBox.Text.Trim(),
                    City = CityBox.Text.Trim(),
                    Reference = ReferenceBox.Text.Trim(),
                },
            ];
        }

        var draft = new CustomerDraft(
            NameBox.Text.Trim(),
            PhoneBox.Text.Trim(),
            DocumentBox.Text.Trim(),
            EmailBox.Text.Trim(),
            NotesBox.Text.Trim(),
            addresses);

        var error = draft.Validate(requireAddress: _existing == null);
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
