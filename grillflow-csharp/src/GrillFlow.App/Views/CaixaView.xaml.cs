using System.Windows;
using System.Windows.Media.Animation;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

public partial class CaixaView : System.Windows.Controls.UserControl
{
    public CaixaView()
    {
        InitializeComponent();
        Loaded += OnLoaded;
    }

    private void OnLoaded(object sender, RoutedEventArgs e)
    {
        if (TryFindResource("EnterStory") is Storyboard story)
            story.Begin(this);
    }
}
