using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

namespace GrillFlow.App.Views;

/// <summary>Placeholder das telas da gaveta lateral que ainda não foram construídas.</summary>
public sealed class ComingSoonView : UserControl
{
    public ComingSoonView(string title)
    {
        var panel = new StackPanel
        {
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
        };
        panel.Children.Add(new TextBlock
        {
            Text = title,
            FontSize = 22,
            FontWeight = FontWeights.Bold,
            HorizontalAlignment = HorizontalAlignment.Center,
            Foreground = Brushes.White,
        });
        panel.Children.Add(new TextBlock
        {
            Text = "Em breve",
            FontSize = 13,
            Margin = new Thickness(0, 6, 0, 0),
            HorizontalAlignment = HorizontalAlignment.Center,
            Foreground = new SolidColorBrush(Color.FromRgb(0x9A, 0xA0, 0xA6)),
        });
        Content = panel;
    }
}
