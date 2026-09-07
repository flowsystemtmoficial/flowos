using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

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
    private readonly Func<string, CancellationToken, Task<UsernameCheckResult?>>? _checkUsername;
    private readonly DispatcherTimer _usernameTimer;
    private bool _usernameTouched;
    private bool _passwordTouched;
    private bool _suppressUsernameTouch;
    private bool _suppressPasswordTouch;
    private bool _usernameAvailable = true;

    public EmployeeEditorResult? Result { get; private set; }

    public EmployeeEditorWindow(
        Employee? employee = null,
        Func<string, CancellationToken, Task<UsernameCheckResult?>>? checkUsername = null)
    {
        InitializeComponent();
        _isEdit = employee != null;
        _avatarUrl = employee?.AvatarUrl;
        _corCargo = employee?.CorCargo;
        _checkUsername = checkUsername;

        _usernameTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(500) };
        _usernameTimer.Tick += async (_, _) =>
        {
            _usernameTimer.Stop();
            await CheckUsernameNowAsync();
        };

        Title = _isEdit ? "Editar colaborador" : "Novo colaborador";
        TitleText.Text = Title;
        NomeBox.Text = employee?.Name ?? "";
        CargoBox.ItemsSource = Roles;
        var role = employee?.Role ?? "Garçom";
        CargoBox.SelectedItem = Roles.Contains(role) ? role : "Garçom";

        ToggleButton.Visibility = _isEdit ? Visibility.Visible : Visibility.Collapsed;
        CreateAccountButton.Visibility = _isEdit ? Visibility.Visible : Visibility.Collapsed;
        DeleteButton.Visibility = _isEdit ? Visibility.Visible : Visibility.Collapsed;
        AccountPanel.Visibility = Visibility.Visible;

        if (_isEdit)
        {
            SetUsername(GrillUsernames.SuggestFromName(employee!.Name));
        }
        else
        {
            SaveButton.Content = "Cadastrar colaborador e conta";
            SetPassword(GrillUsernames.SuggestPassword(role));
        }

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
        if (!_usernameTouched)
            SetUsername(GrillUsernames.SuggestFromName(NomeBox.Text));
    }

    private void CargoBox_OnSelectionChanged(object sender, System.Windows.Controls.SelectionChangedEventArgs e)
    {
        if (PasswordBox == null || _isEdit || _passwordTouched) return;
        var role = CargoBox.SelectedItem as string ?? "Garçom";
        SetPassword(GrillUsernames.SuggestPassword(role));
    }

    private void UsernameBox_OnTextChanged(object sender, System.Windows.Controls.TextChangedEventArgs e)
    {
        if (!_suppressUsernameTouch) _usernameTouched = true;
        _usernameTimer.Stop();
        _usernameTimer.Start();
    }

    private void PasswordBox_OnTextChanged(object sender, System.Windows.Controls.TextChangedEventArgs e)
    {
        if (!_suppressPasswordTouch) _passwordTouched = true;
    }

    private void SetUsername(string value)
    {
        _suppressUsernameTouch = true;
        UsernameBox.Text = value;
        _suppressUsernameTouch = false;
    }

    private void SetPassword(string value)
    {
        _suppressPasswordTouch = true;
        PasswordBox.Text = value;
        _suppressPasswordTouch = false;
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

    private async void Save_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(NomeBox.Text))
        {
            ErrorText.Text = "Nome obrigatório";
            return;
        }

        if (!_isEdit)
        {
            if (!await ValidateAccountFieldsAsync()) return;
            Result = BuildAccountResult();
            DialogResult = true;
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

    private async void CreateAccount_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(NomeBox.Text))
        {
            ErrorText.Text = "Nome obrigatório";
            return;
        }
        if (!await ValidateAccountFieldsAsync()) return;

        Result = BuildAccountResult();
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

    private EmployeeEditorResult BuildAccountResult() => new()
    {
        CreateAccount = true,
        Name = NomeBox.Text.Trim(),
        Role = CargoBox.SelectedItem as string ?? "Garçom",
        Username = UsernameBox.Text.Trim().ToLowerInvariant(),
        Password = PasswordBox.Text,
        AvatarUrl = _avatarUrl,
        CorCargo = _corCargo,
    };

    private async Task<bool> ValidateAccountFieldsAsync()
    {
        _usernameTimer.Stop();
        var username = UsernameBox.Text.Trim().ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(username))
        {
            ErrorText.Text = "Informe o usuário de login";
            return false;
        }
        if (string.IsNullOrWhiteSpace(PasswordBox.Text))
        {
            ErrorText.Text = "Informe a senha inicial";
            return false;
        }

        await CheckUsernameNowAsync();
        if (!_usernameAvailable)
        {
            ErrorText.Text = UsernameStatusText.Text;
            return false;
        }

        ErrorText.Text = "";
        return true;
    }

    private async Task CheckUsernameNowAsync()
    {
        var username = UsernameBox.Text.Trim().ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(username) || _checkUsername == null)
        {
            _usernameAvailable = !string.IsNullOrWhiteSpace(username);
            UsernameStatusText.Text = "";
            return;
        }

        try
        {
            var check = await _checkUsername(username, CancellationToken.None);
            if (check == null || check.Available)
            {
                _usernameAvailable = true;
                UsernameStatusText.Foreground = new SolidColorBrush(Color.FromRgb(0x4C, 0xAF, 0x50));
                UsernameStatusText.Text = "Usuário disponível";
                return;
            }

            _usernameAvailable = false;
            UsernameStatusText.Foreground = new SolidColorBrush(Color.FromRgb(0xFF, 0xB3, 0x00));
            UsernameStatusText.Text = GrillUsernames.FormatTaken(username, check);
        }
        catch (Exception ex)
        {
            _usernameAvailable = false;
            UsernameStatusText.Foreground = new SolidColorBrush(Color.FromRgb(0xFF, 0xB3, 0x00));
            UsernameStatusText.Text = "Não foi possível validar o usuário. " + ex.Message;
        }
    }
}
