using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;

namespace GrillFlow.App.Views;

/// <summary>Resposta do diálogo "Venda registrada": imprimir ou não, e se vale para as próximas vendas.</summary>
public sealed record OrderPrintChoice(bool Print, bool Remember);

/// <summary>
/// "Venda Registrada! Deseja imprimir?": ESC = não imprimir, ENTER = imprimir.
/// Montada em código para seguir o padrão das outras janelas do app.
/// </summary>
public sealed class OrderPrintPromptWindow : Window
{
    private static readonly Brush Green = new SolidColorBrush(Color.FromRgb(0x4C, 0xAF, 0x50));
    private static readonly Brush Dark = new SolidColorBrush(Color.FromRgb(0x33, 0x33, 0x33));
    private static readonly Brush Muted = new SolidColorBrush(Color.FromRgb(0x66, 0x66, 0x66));

    private readonly CheckBox _remember;

    public OrderPrintChoice? Result { get; private set; }

    public OrderPrintPromptWindow(string title = "Venda Registrada!", string? subtitle = null)
    {
        Title = title;
        Width = 420;
        SizeToContent = SizeToContent.Height;
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        ResizeMode = ResizeMode.NoResize;
        ShowInTaskbar = false;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        Owner = Application.Current?.MainWindow;

        var check = new Grid { Width = 84, Height = 84, HorizontalAlignment = HorizontalAlignment.Center };
        check.Children.Add(new Ellipse { Stroke = Green, StrokeThickness = 4 });
        check.Children.Add(new System.Windows.Shapes.Path
        {
            Data = Geometry.Parse("M 24,43 L 37,56 L 61,30"),
            Stroke = Green,
            StrokeThickness = 5,
            StrokeStartLineCap = PenLineCap.Round,
            StrokeEndLineCap = PenLineCap.Round,
            StrokeLineJoin = PenLineJoin.Round,
        });

        _remember = new CheckBox
        {
            Content = "Salvar escolha e não perguntar novamente",
            Foreground = Muted,
            FontSize = 12,
            FontStyle = FontStyles.Italic,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalContentAlignment = VerticalAlignment.Center,
            Margin = new Thickness(0, 22, 0, 16),
        };

        var no = new Button
        {
            Content = "NÃO IMPRIMIR [ESC]",
            Padding = new Thickness(14, 9, 14, 9),
            Margin = new Thickness(0, 0, 10, 0),
            Background = Brushes.White,
            Foreground = Dark,
            BorderBrush = new SolidColorBrush(Color.FromRgb(0xCC, 0xCC, 0xCC)),
            FontWeight = FontWeights.SemiBold,
            Cursor = Cursors.Hand,
            IsCancel = true,
        };
        var yes = new Button
        {
            Content = "SIM, IMPRIMIR [ENTER]",
            Padding = new Thickness(14, 9, 14, 9),
            Background = Green,
            Foreground = Brushes.White,
            BorderBrush = Green,
            FontWeight = FontWeights.Bold,
            Cursor = Cursors.Hand,
            IsDefault = true,
        };
        no.Click += (_, _) => Finish(false);
        yes.Click += (_, _) => Finish(true);

        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
        buttons.Children.Add(no);
        buttons.Children.Add(yes);

        var panel = new StackPanel { Margin = new Thickness(28, 32, 28, 28) };
        panel.Children.Add(check);
        panel.Children.Add(new TextBlock
        {
            Text = title,
            FontSize = 20,
            FontWeight = FontWeights.SemiBold,
            Foreground = Dark,
            HorizontalAlignment = HorizontalAlignment.Center,
            Margin = new Thickness(0, 22, 0, 4),
        });
        if (!string.IsNullOrWhiteSpace(subtitle))
            panel.Children.Add(new TextBlock
            {
                Text = subtitle,
                FontSize = 18,
                Foreground = Dark,
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 0, 0, 10),
            });
        panel.Children.Add(new TextBlock
        {
            Text = "Deseja imprimir?",
            FontSize = 15,
            Foreground = Muted,
            HorizontalAlignment = HorizontalAlignment.Center,
        });
        panel.Children.Add(_remember);
        panel.Children.Add(buttons);

        Content = new Border
        {
            Background = Brushes.White,
            CornerRadius = new CornerRadius(6),
            Margin = new Thickness(12),
            Child = panel,
            Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 18, ShadowDepth = 2, Opacity = 0.35 },
        };

        Loaded += (_, _) => yes.Focus();
    }

    private void Finish(bool print)
    {
        Result = new OrderPrintChoice(print, _remember.IsChecked == true);
        DialogResult = true;
    }
}
