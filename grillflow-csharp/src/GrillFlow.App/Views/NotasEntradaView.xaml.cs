using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;

namespace GrillFlow.App.Views;

public partial class NotasEntradaView : UserControl
{
    public NotasEntradaView() => InitializeComponent();

    /// <summary>Abre o menu Manual / Importar logo abaixo do botão "+".</summary>
    private void AddButton_Click(object sender, RoutedEventArgs e)
    {
        if (AddButton.ContextMenu is not { } menu) return;
        menu.DataContext = DataContext; // popup fica fora da árvore visual: sem isso os comandos não resolvem
        menu.PlacementTarget = AddButton;
        menu.Placement = PlacementMode.Bottom;
        menu.IsOpen = true;
    }
}
