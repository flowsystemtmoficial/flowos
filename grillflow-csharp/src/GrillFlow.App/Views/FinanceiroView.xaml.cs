using System.Windows;
using System.Windows.Media.Animation;

namespace GrillFlow.App.Views;

public partial class FinanceiroView : System.Windows.Controls.UserControl
{
    public FinanceiroView()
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
