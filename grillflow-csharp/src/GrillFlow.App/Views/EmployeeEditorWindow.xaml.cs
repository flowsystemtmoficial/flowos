using System.Globalization;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using GrillFlow.Core;
using GrillFlow.Core.Models;

namespace GrillFlow.App.Views;

public sealed class EmployeeEditorResult
{
    public bool Saved { get; init; }
    public bool Deleted { get; init; }
    public bool Toggled { get; init; }
    public bool CreateAccount { get; init; }
    public string Name { get; init; } = "";
    public string Role { get; init; } = "Garçom";
    public string? Username { get; init; }
    public string? Password { get; init; }
    public string? AvatarUrl { get; init; }
    public string? CorCargo { get; init; }
}

public partial class EmployeeEditorWindow : Window
{
    private static readonly string[] Roles = ["Garçom", "Churrasqueiro", "Caixa", "Gerente"];
    private readonly bool _isEdit;
    private readonly string? _avatarUrl;
    private readonly string? _corCargo;

    public EmployeeEditorResult? Result { get; private set; }

    public EmployeeEditorWindow(Employee? employee = null)
    {
        InitializeComponent();
        _isEdit = employee != null;
        _avatarUrl = employee?.AvatarUrl;
        _corCargo = employee?.CorCargo;

        Title = _isEdit ? "Editar colaborador" : "Novo colaborador";
        TitleText.Text = Title;
        NomeBox.Text = employee?.Name ?? "";
        CargoBox.ItemsSource = Roles;
        var role = employee?.Role ?? "Garçom";
        CargoBox.SelectedItem = Roles.Contains(role) ? role : "Garçom";

        ToggleButton.Visibility = _isEdit ? Visibility.Visible : Visibility.Collapsed;
        CreateAccountButton.Visibility = _isEdit ? Visibility.Visible : Visibility.Collapsed;
        DeleteButton.Visibility = _isEdit ? Visibility.Visible : Visibility.Collapsed;
        AccountPanel.Visibility = _isEdit ? Visibility.Visible : Visibility.Collapsed;

        if (_isEdit)
            UsernameBox.Text = SuggestUsername(employee!.Name);

        ApplyPhoto();
        UpdateInitials();
        NomeBox.Focus();
    }

    private void ApplyPhoto()
    {
        var url = MediaUrl.Normalize(_avatarUrl);
        if (url is null)
        {
            PhotoEllipse.Visibility = Visibility.Collapsed;
            return;
        }

        try
        {
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.UriSource = new Uri(url, UriKind.Absolute);
            bmp.DecodePixelWidth = 208;
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            bmp.EndInit();
            if (bmp.CanFreeze) bmp.Freeze();
            PhotoBrush.ImageSource = bmp;
            PhotoEllipse.Visibility = Visibility.Visible;
        }
        catch
        {
            PhotoEllipse.Visibility = Visibility.Collapsed;
        }
    }

    private void NomeBox_OnTextChanged(object sender, System.Windows.Controls.TextChangedEventArgs e)
    {
        UpdateInitials();
        if (_isEdit && string.IsNullOrWhiteSpace(UsernameBox.Text))
            UsernameBox.Text = SuggestUsername(NomeBox.Text);
    }

    private void UpdateInitials()
    {
        var name = NomeBox.Text.Trim();
        var parts = name.Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        if (parts.Length == 0)
        {
            InitialsText.Text = "?";
            return;
        }

        static char Letter(string s) => char.ToUpperInvariant(s.FirstOrDefault(char.IsLetter));
        if (parts.Length == 1)
        {
            var letters = parts[0].Where(char.IsLetter).Take(2).Select(char.ToUpperInvariant).ToArray();
            InitialsText.Text = letters.Length == 0 ? "?" : new string(letters);
            return;
        }

        var a = Letter(parts[0]);
        var b = Letter(parts[^1]);
        InitialsText.Text = a == '\0' && b == '\0' ? "?" : $"{(a == '\0' ? b : a)}{(b == '\0' ? "" : b.ToString())}";
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(NomeBox.Text))
        {
            ErrorText.Text = "Nome obrigatório";
            return;
        }

        Result = new EmployeeEditorResult
        {
            Saved = true,
            Name = NomeBox.Text.Trim(),
            Role = CargoBox.SelectedItem as string ?? "Garçom",
            AvatarUrl = _avatarUrl,
            CorCargo = _corCargo,
        };
        DialogResult = true;
    }

    private void Toggle_Click(object sender, RoutedEventArgs e)
    {
        Result = new EmployeeEditorResult { Toggled = true };
        DialogResult = true;
    }

    private void CreateAccount_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(NomeBox.Text))
        {
            ErrorText.Text = "Nome obrigatório";
            return;
        }
        if (string.IsNullOrWhiteSpace(UsernameBox.Text))
        {
            ErrorText.Text = "Informe o usuário de login";
            return;
        }
        if (string.IsNullOrWhiteSpace(PasswordBox.Text))
        {
            ErrorText.Text = "Informe a senha inicial";
            return;
        }

        Result = new EmployeeEditorResult
        {
            CreateAccount = true,
            Name = NomeBox.Text.Trim(),
            Role = CargoBox.SelectedItem as string ?? "Garçom",
            Username = UsernameBox.Text.Trim(),
            Password = PasswordBox.Text,
            AvatarUrl = _avatarUrl,
            CorCargo = _corCargo,
        };
        DialogResult = true;
    }

    private void Delete_Click(object sender, RoutedEventArgs e)
    {
        if (MessageBox.Show(this, "Remover este colaborador?", "Confirmar",
                MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes)
            return;

        Result = new EmployeeEditorResult { Deleted = true };
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;

    private static string SuggestUsername(string fullName)
    {
        var parts = fullName.Trim().ToLowerInvariant()
            .Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        if (parts.Length == 0) return "";
        static string Norm(string s) =>
            string.Concat(s.Normalize(NormalizationForm.FormD)
                .Where(c => CharUnicodeInfo.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark)
                .Where(char.IsLetterOrDigit));
        var baseName = Norm(parts[0]);
        if (parts.Length > 1) baseName += "." + Norm(parts[^1]);
        return baseName;
    }
}
