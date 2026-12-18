using System.Windows;
using GrillFlow.App.ViewModels;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Views;

/// <summary>Editor de pedido do quadro (delivery, balcão ou ficha). A lógica fica em <see cref="DeliveryOrderEditorViewModel"/>.</summary>
public partial class DeliveryOrderEditorWindow : Window
{
    private readonly DeliveryOrderEditorViewModel _vm;

    public DeliveryCreateRequest? Result { get; private set; }

    public DeliveryOrderEditorWindow(DeliveryEditorContext context)
    {
        InitializeComponent();
        _vm = new DeliveryOrderEditorViewModel(context);
        DataContext = _vm;
        Loaded += (_, _) => MenuSearchBox.Focus();
    }

    private void Create_Click(object sender, RoutedEventArgs e)
    {
        var request = _vm.TryBuild();
        if (request == null) return; // a mensagem já está no rodapé

        Result = request;
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
