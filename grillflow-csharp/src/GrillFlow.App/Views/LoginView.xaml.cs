using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

public partial class LoginView : UserControl
{
    private bool _syncingPassword;

    public LoginView()
    {
        InitializeComponent();
        DataContextChanged += (_, args) =>
        {
            if (args.OldValue is LoginViewModel oldVm)
            {
                oldVm.VideoPathChanged -= TryPlayVideo;
                oldVm.FocusRequested -= FocusCurrentPanel;
                oldVm.PropertyChanged -= Vm_OnPropertyChanged;
            }
            if (args.NewValue is LoginViewModel newVm)
            {
                newVm.VideoPathChanged += TryPlayVideo;
                newVm.FocusRequested += FocusCurrentPanel;
                newVm.PropertyChanged += Vm_OnPropertyChanged;
                SyncPasswordUi(newVm);
                UpdateBusyUi(newVm.IsBusy);
            }
            TryPlayVideo();
        };
    }

    private void Vm_OnPropertyChanged(object? sender, System.ComponentModel.PropertyChangedEventArgs e)
    {
        if (sender is not LoginViewModel vm) return;
        if (e.PropertyName is nameof(LoginViewModel.IsPasswordVisible) or nameof(LoginViewModel.Password))
            SyncPasswordUi(vm);
        if (e.PropertyName == nameof(LoginViewModel.IsBusy))
            UpdateBusyUi(vm.IsBusy);
        if (e.PropertyName == nameof(LoginViewModel.ErrorMessage) && !string.IsNullOrWhiteSpace(vm.ErrorMessage))
            PlayShake();
    }

    private void SyncPasswordUi(LoginViewModel vm)
    {
        _syncingPassword = true;
        try
        {
            if (!vm.IsPasswordVisible && PasswordBox.Password != vm.Password)
                PasswordBox.Password = vm.Password ?? "";
            PasswordToggleGlyph.Text = vm.IsPasswordVisible ? "\uED1A" : "\uE7B3";
            PasswordToggleButton.ToolTip = vm.IsPasswordVisible ? "Ocultar senha" : "Mostrar senha";
        }
        finally
        {
            _syncingPassword = false;
        }
    }

    private void UpdateBusyUi(bool busy)
    {
        SubmitIdle.Visibility = busy ? Visibility.Collapsed : Visibility.Visible;
        SubmitBusy.Visibility = busy ? Visibility.Visible : Visibility.Collapsed;
        if (busy) Begin("Spin"); else Stop("Spin");
        SubmitButton.IsEnabled = !busy;
        LoginBox.IsEnabled = !busy;
        PasswordBox.IsEnabled = !busy;
        PasswordRevealBox.IsEnabled = !busy;
    }

    private void PasswordBox_OnPasswordChanged(object sender, RoutedEventArgs e)
    {
        if (_syncingPassword) return;
        if (DataContext is LoginViewModel vm && sender is PasswordBox box)
            vm.Password = box.Password;
    }

    private void TogglePassword_OnClick(object sender, RoutedEventArgs e)
    {
        if (DataContext is not LoginViewModel vm) return;
        if (!vm.IsPasswordVisible)
            vm.Password = PasswordBox.Password;
        vm.IsPasswordVisible = !vm.IsPasswordVisible;
        if (vm.IsPasswordVisible)
            PasswordRevealBox.Focus();
        else
            PasswordBox.Focus();
    }

    private void LoginBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter)
        {
            e.Handled = true;
            if (PasswordBox.Visibility == Visibility.Visible)
                PasswordBox.Focus();
            else
                PasswordRevealBox.Focus();
        }
    }

    private void PasswordBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter)
        {
            e.Handled = true;
            TrySubmit();
        }
    }

    private void PasswordRevealBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter)
        {
            e.Handled = true;
            TrySubmit();
        }
    }

    private void TrySubmit()
    {
        if (DataContext is not LoginViewModel vm) return;
        System.Windows.Input.ICommand cmd = vm.Mode switch
        {
            LoginMode.ForgotEmail => vm.SendResetCodeCommand,
            LoginMode.ForgotCode => vm.ConfirmResetCommand,
            LoginMode.Pin => vm.SubmitPinCommand,
            _ => vm.SubmitCommand,
        };
        if (cmd.CanExecute(null))
            cmd.Execute(null);
    }

    private void SubmitButton_OnClick(object sender, RoutedEventArgs e) => TrySubmit();

    private void ResetEmailBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter) return;
        e.Handled = true;
        TrySubmit();
    }

    private void ResetCodeBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter) return;
        e.Handled = true;
        NewPasswordBox.Focus();
    }

    private void NewPasswordBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter) return;
        e.Handled = true;
        ConfirmPasswordBox.Focus();
    }

    private void ConfirmPasswordBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter) return;
        e.Handled = true;
        TrySubmit();
    }

    private void NewPasswordBox_OnPasswordChanged(object sender, RoutedEventArgs e)
    {
        if (_syncingPassword) return;
        if (DataContext is LoginViewModel vm)
            vm.NewPassword = NewPasswordBox.Password;
    }

    private void ConfirmPasswordBox_OnPasswordChanged(object sender, RoutedEventArgs e)
    {
        if (_syncingPassword) return;
        if (DataContext is LoginViewModel vm)
            vm.ConfirmPassword = ConfirmPasswordBox.Password;
    }

    // Teclado no PIN; Esc volta um passo nos painéis de PIN e de recuperação.
    protected override void OnPreviewKeyDown(KeyEventArgs e)
    {
        if (DataContext is LoginViewModel { Mode: LoginMode.Pin } pinVm)
        {
            var digit = e.Key switch
            {
                >= Key.D0 and <= Key.D9 when Keyboard.Modifiers == ModifierKeys.None => e.Key - Key.D0,
                >= Key.NumPad0 and <= Key.NumPad9 => e.Key - Key.NumPad0,
                _ => -1,
            };
            if (digit >= 0) pinVm.TypePinCommand.Execute(digit.ToString());
            else if (e.Key == Key.Back) pinVm.ErasePinCommand.Execute(null);
            else if (e.Key == Key.Enter) TrySubmit();
            else if (e.Key == Key.Escape) pinVm.ShowOperatorsCommand.Execute(null);
            else
            {
                base.OnPreviewKeyDown(e);
                return;
            }
            e.Handled = true;
            return;
        }

        if (e.Key == Key.Escape && DataContext is LoginViewModel { Mode: LoginMode.ForgotEmail or LoginMode.ForgotCode } vm)
        {
            e.Handled = true;
            vm.BackToLoginCommand.Execute(null);
            return;
        }
        base.OnPreviewKeyDown(e);
    }

    protected override void OnPreviewKeyUp(KeyEventArgs e)
    {
        UpdateCapsLock();
        base.OnPreviewKeyUp(e);
    }

    // Cobre a troca de campo e a volta para a janela com o Caps Lock já alterado.
    protected override void OnGotKeyboardFocus(KeyboardFocusChangedEventArgs e)
    {
        UpdateCapsLock();
        base.OnGotKeyboardFocus(e);
    }

    private void UpdateCapsLock()
    {
        var visibility = Keyboard.IsKeyToggled(Key.CapsLock) ? Visibility.Visible : Visibility.Collapsed;
        CapsLockWarning.Visibility = visibility;
        NewCapsLockWarning.Visibility = visibility;
    }

    /// <summary>Foca o primeiro campo do painel atual e limpa PasswordBoxes que a VM zerou.</summary>
    private void FocusCurrentPanel()
    {
        if (DataContext is not LoginViewModel vm) return;
        _syncingPassword = true;
        try
        {
            if (string.IsNullOrEmpty(vm.NewPassword) && NewPasswordBox.Password.Length > 0)
                NewPasswordBox.Password = "";
            if (string.IsNullOrEmpty(vm.ConfirmPassword) && ConfirmPasswordBox.Password.Length > 0)
                ConfirmPasswordBox.Password = "";
            if (string.IsNullOrEmpty(vm.Password) && PasswordBox.Password.Length > 0)
                PasswordBox.Password = "";
        }
        finally
        {
            _syncingPassword = false;
        }

        Dispatcher.BeginInvoke(() =>
        {
            switch (vm.Mode)
            {
                case LoginMode.ForgotEmail: ResetEmailBox.Focus(); break;
                case LoginMode.ForgotCode: ResetCodeBox.Focus(); break;
                case LoginMode.Pin: PinPanel.Focus(); break;
                case LoginMode.Operators: break;
                default:
                    if (string.IsNullOrWhiteSpace(vm.Login)) LoginBox.Focus();
                    else if (PasswordBox.Visibility == Visibility.Visible) PasswordBox.Focus();
                    else PasswordRevealBox.Focus();
                    break;
            }
        }, System.Windows.Threading.DispatcherPriority.Input);
    }

    private void LoginView_OnLoaded(object sender, RoutedEventArgs e)
    {
        TryPlayVideo();
        UpdateCapsLock();
        Begin("LogoEnter");
        Begin("CardEnter");
        Begin("KenBurns");
        Begin("HaloBreath");
        FocusCurrentPanel();
    }

    private void LoginView_OnUnloaded(object sender, RoutedEventArgs e)
    {
        try
        {
            StopEmbers();
            Stop("KenBurns");
            Stop("HaloBreath");
            Stop("Spin");
            BgVideo.Stop();
            BgVideo.Source = null;
        }
        catch { }
    }

    private void Begin(string key)
    {
        if (Resources[key] is Storyboard sb)
            sb.Begin(this, true);
    }

    private void Stop(string key)
    {
        try
        {
            if (Resources[key] is Storyboard sb)
                sb.Stop(this);
        }
        catch (InvalidOperationException) { }
    }

    // ---- Vídeo / fallback ----

    private void TryPlayVideo()
    {
        if (DataContext is not LoginViewModel vm) return;
        var path = vm.VideoPath;
        if (string.IsNullOrWhiteSpace(path) || !File.Exists(path))
        {
            ShowFallback();
            return;
        }

        try
        {
            BgVideo.Visibility = Visibility.Visible;
            BgVideo.Source = new Uri(path, UriKind.Absolute);
            BgVideo.Position = TimeSpan.Zero;
            BgVideo.Play();
        }
        catch
        {
            ShowFallback();
        }
    }

    private void ShowFallback()
    {
        BgVideo.Visibility = Visibility.Collapsed;
        FallbackLayer.Visibility = Visibility.Visible;
        StartEmbers();
    }

    private void BgVideo_OnMediaOpened(object sender, RoutedEventArgs e)
    {
        StopEmbers();
        FallbackLayer.Visibility = Visibility.Collapsed;
        BgVideo.Visibility = Visibility.Visible;
        Begin("VideoFadeIn");
    }

    private void BgVideo_OnMediaEnded(object sender, RoutedEventArgs e)
    {
        try
        {
            BgVideo.Position = TimeSpan.Zero;
            BgVideo.Play();
        }
        catch { }
    }

    private void BgVideo_OnMediaFailed(object sender, ExceptionRoutedEventArgs e) => ShowFallback();

    // ---- Brasas ----

    private sealed class Ember
    {
        public Ellipse Shape = null!;
        public double X, Y, Speed, Drift, Phase, Size, BaseOpacity;
    }

    private readonly List<Ember> _embers = new();
    private readonly Random _rng = new();
    private bool _embersRunning;
    private DateTime _lastEmberTick;

    private void StartEmbers()
    {
        if (_embersRunning) return;
        _embersRunning = true;
        _lastEmberTick = DateTime.UtcNow;
        if (_embers.Count == 0)
        {
            for (var i = 0; i < 46; i++)
            {
                var ember = new Ember();
                ResetEmber(ember, true);
                var color = i % 3 == 0 ? Color.FromRgb(0xFF, 0xB3, 0x00) : Color.FromRgb(0xFF, 0x45, 0x00);
                ember.Shape = new Ellipse
                {
                    Width = ember.Size,
                    Height = ember.Size,
                    Fill = new SolidColorBrush(color),
                    Effect = new System.Windows.Media.Effects.BlurEffect { Radius = ember.Size > 5 ? 3 : 1 },
                    IsHitTestVisible = false
                };
                EmberCanvas.Children.Add(ember.Shape);
                _embers.Add(ember);
            }
        }
        CompositionTarget.Rendering += OnEmberFrame;
    }

    private void StopEmbers()
    {
        if (!_embersRunning) return;
        _embersRunning = false;
        CompositionTarget.Rendering -= OnEmberFrame;
    }

    private void ResetEmber(Ember e, bool randomY)
    {
        var w = Math.Max(ActualWidth, 1280);
        var h = Math.Max(ActualHeight, 720);
        e.X = _rng.NextDouble() * w;
        e.Y = randomY ? _rng.NextDouble() * h : h + _rng.NextDouble() * 40;
        e.Size = 2 + _rng.NextDouble() * 6;
        e.Speed = 30 + _rng.NextDouble() * 90;
        e.Drift = 10 + _rng.NextDouble() * 30;
        e.Phase = _rng.NextDouble() * Math.PI * 2;
        e.BaseOpacity = 0.35 + _rng.NextDouble() * 0.6;
    }

    private void OnEmberFrame(object? sender, EventArgs args)
    {
        var now = DateTime.UtcNow;
        var dt = Math.Min((now - _lastEmberTick).TotalSeconds, 0.1);
        _lastEmberTick = now;
        var t = now.Ticks / (double)TimeSpan.TicksPerSecond;
        var h = Math.Max(ActualHeight, 1);

        foreach (var e in _embers)
        {
            e.Y -= e.Speed * dt;
            if (e.Y < -20)
                ResetEmber(e, false);
            var x = e.X + Math.Sin(t * 0.8 + e.Phase) * e.Drift;
            Canvas.SetLeft(e.Shape, x);
            Canvas.SetTop(e.Shape, e.Y);
            var life = Math.Clamp(e.Y / h, 0, 1);
            e.Shape.Opacity = e.BaseOpacity * Math.Min(1, life * 1.6);
        }
    }

    // ---- Erro / ocupado ----

    private void PlayShake() => Begin("CardShake");
}
