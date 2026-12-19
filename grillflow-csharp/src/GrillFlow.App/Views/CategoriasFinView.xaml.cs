using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

public partial class CategoriasFinView : UserControl
{
    private static readonly Brush RowBorderNormal = Frozen("#28FFFFFF");
    private static readonly Brush RowBorderDrop = Frozen("#FFFF4500");

    public CategoriasFinView() => InitializeComponent();

    private static Brush Frozen(string hex)
    {
        var brush = (SolidColorBrush)new BrushConverter().ConvertFromString(hex)!;
        brush.Freeze();
        return brush;
    }

    private CategoriasFinViewModel? Vm => DataContext as CategoriasFinViewModel;

    private static CategoryRowViewModel? RowOf(object sender) =>
        (sender as FrameworkElement)?.DataContext as CategoryRowViewModel;

    // —— Arrastar para reordenar ——
    private void Grip_PreviewMouseMove(object sender, MouseEventArgs e)
    {
        if (e.LeftButton != MouseButtonState.Pressed) return;
        if (RowOf(sender) is { } row)
            DragDrop.DoDragDrop((DependencyObject)sender, new DataObject(typeof(CategoryRowViewModel), row), DragDropEffects.Move);
    }

    private void Row_DragEnter(object sender, DragEventArgs e)
    {
        if (sender is Border b) b.BorderBrush = RowBorderDrop;
    }

    private void Row_DragLeave(object sender, DragEventArgs e)
    {
        if (sender is Border b) b.BorderBrush = RowBorderNormal;
    }

    private async void Row_Drop(object sender, DragEventArgs e)
    {
        if (sender is Border b) b.BorderBrush = RowBorderNormal;
        if (RowOf(sender) is not { } target) return;
        if (e.Data.GetData(typeof(CategoryRowViewModel)) is not CategoryRowViewModel dragged) return;
        if (Vm is { } vm) await vm.MoveAsync(dragged, target);
    }

    // —— Cor ——
    private void ColorSwatch_Click(object sender, RoutedEventArgs e)
    {
        if (RowOf(sender) is { } row) row.IsPaletteOpen = true;
    }

    private void PaletteColor_Click(object sender, RoutedEventArgs e)
    {
        if (sender is not Button { DataContext: string hex } button) return;
        // O ItemsControl da paleta herda o DataContext da linha.
        DependencyObject? p = button;
        while (p != null && !(p is ItemsControl { DataContext: CategoryRowViewModel }))
            p = VisualTreeHelper.GetParent(p);
        if (p is ItemsControl { DataContext: CategoryRowViewModel row }) row.Color = hex;
    }

    // —— Nome ——
    private void NameBox_Loaded(object sender, RoutedEventArgs e)
    {
        if (sender is TextBox { DataContext: CategoryRowViewModel { IsNew: true } row } box)
        {
            row.IsNew = false;
            box.Focus();
            box.SelectAll();
        }
    }

    private void NameBox_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter) return;
        // Tirar o foco confirma a edição (o binding grava ao perder o foco).
        Keyboard.ClearFocus();
        e.Handled = true;
    }
}
