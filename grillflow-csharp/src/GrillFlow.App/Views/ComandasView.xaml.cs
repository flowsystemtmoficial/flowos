using System.Windows;
using System.Windows.Media.Animation;

namespace GrillFlow.App.Views;

public partial class ComandasView : System.Windows.Controls.UserControl
{
    public ComandasView()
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
