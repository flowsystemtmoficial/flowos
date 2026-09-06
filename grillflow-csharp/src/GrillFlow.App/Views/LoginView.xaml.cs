using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media.Animation;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

public partial class LoginView : UserControl
{
    private bool _syncingPassword;
    private Storyboard? _glowPulse;

    public LoginView()
    {
        InitializeComponent();
        DataContextChanged += (_, args) =>
        {
            if (args.OldValue is LoginViewModel oldVm)
            {
                oldVm.VideoPathChanged -= TryPlayVideo;
                oldVm.PropertyChanged -= Vm_OnPropertyChanged;
            }
            if (args.NewValue is LoginViewModel newVm)
            {
                newVm.VideoPathChanged += TryPlayVideo;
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
    }

    private void SyncPasswordUi(LoginViewModel vm)
    {
        _syncingPassword = true;
        try
        {
            if (!vm.IsPasswordVisible && PasswordBox.Password != vm.Password)
                PasswordBox.Password = vm.Password ?? "";
            PasswordToggleGlyph.Text = vm.IsPasswordVisible ? "ABC" : "•••";
            PasswordToggleGlyph.ToolTip = vm.IsPasswordVisible ? "Ocultar senha" : "Mostrar senha";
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
        if (DataContext is LoginViewModel { SubmitCommand: { } cmd } && cmd.CanExecute(null))
            cmd.Execute(null);
    }

    private void LoginView_OnLoaded(object sender, RoutedEventArgs e)
    {
        TryPlayVideo();
        if (Resources["HeroEnter"] is Storyboard hero)
            hero.Begin(this);
        if (Resources["FormEnter"] is Storyboard form)
            form.Begin(this);
        if (Resources["GlowPulse"] is Storyboard glow)
        {
            _glowPulse = glow;
            glow.Begin(this, true);
        }
        Dispatcher.BeginInvoke(() => LoginBox.Focus(), System.Windows.Threading.DispatcherPriority.Input);
    }

    private void LoginView_OnUnloaded(object sender, RoutedEventArgs e)
    {
        try
        {
            _glowPulse?.Stop(this);
            BgVideo.Stop();
            BgVideo.Source = null;
        }
        catch { }
    }

    private void TryPlayVideo()
    {
        if (DataContext is not LoginViewModel vm) return;
        var path = vm.VideoPath;
        if (string.IsNullOrWhiteSpace(path) || !File.Exists(path))
        {
            BgVideo.Visibility = Visibility.Collapsed;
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
            BgVideo.Visibility = Visibility.Collapsed;
        }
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

    private void BgVideo_OnMediaFailed(object sender, ExceptionRoutedEventArgs e)
    {
        BgVideo.Visibility = Visibility.Collapsed;
    }
}
