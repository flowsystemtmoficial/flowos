using System.Windows;
using System.Windows.Documents;
using System.Windows.Input;
using FgaDashboard.App.ViewModels;

namespace FgaDashboard.App.Views;

public partial class ConsoleWindow : Window
{
    public string JobId { get; }
    private readonly ConsoleViewModel _vm;
    private bool _searching;

    public ConsoleWindow(ConsoleViewModel vm, string jobId)
    {
        InitializeComponent();
        JobId = jobId;
        _vm = vm;
        DataContext = vm;
        OutputBox.Document = vm.Document;
        vm.RequestClose += () => Dispatcher.Invoke(Close);
    }

    private void OutputBox_TextChanged(object sender, System.Windows.Controls.TextChangedEventArgs e)
    {
        // Não arrasta a tela para o fim enquanto o usuário navega pelos resultados da busca.
        if (!_searching) OutputBox.ScrollToEnd();
    }

    private void Window_Closing(object? sender, System.ComponentModel.CancelEventArgs e)
    {
        _vm.Dispose();
    }

    private void Window_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.F && Keyboard.Modifiers == ModifierKeys.Control)
        {
            SearchBox.Focus();
            SearchBox.SelectAll();
            e.Handled = true;
        }
        else if (e.Key == Key.Escape && SearchBox.IsKeyboardFocusWithin)
        {
            SearchBox.Clear();
            OutputBox.Focus();
            e.Handled = true;
        }
    }

    private void SearchBox_TextChanged(object sender, System.Windows.Controls.TextChangedEventArgs e)
    {
        _searching = SearchBox.Text.Length > 0;
        SearchStatus.Text = "";
        if (_searching) Find(forward: true, fromStart: true);
    }

    private void SearchBox_KeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter) return;
        Find(forward: Keyboard.Modifiers != ModifierKeys.Shift);
        e.Handled = true;
    }

    private void FindNext_Click(object sender, RoutedEventArgs e) => Find(forward: true);
    private void FindPrev_Click(object sender, RoutedEventArgs e) => Find(forward: false);

    /// <summary>Procura o texto digitado a partir da seleção atual; dá a volta ao chegar no fim/início.</summary>
    private void Find(bool forward, bool fromStart = false)
    {
        var query = SearchBox.Text;
        if (query.Length == 0) return;
        _searching = true;

        var doc = OutputBox.Document;
        var origin = fromStart
            ? doc.ContentStart
            : forward ? OutputBox.Selection.End : OutputBox.Selection.Start;

        var range = FindInDocument(doc, origin, query, forward)
                    ?? FindInDocument(doc, forward ? doc.ContentStart : doc.ContentEnd, query, forward);
        if (range is null)
        {
            SearchStatus.Text = "Nada encontrado";
            return;
        }

        OutputBox.Selection.Select(range.Start, range.End);
        range.Start.Paragraph?.BringIntoView();
        SearchStatus.Text = "";
        var rect = range.Start.GetCharacterRect(LogicalDirection.Forward);
        if (!rect.IsEmpty) OutputBox.ScrollToVerticalOffset(OutputBox.VerticalOffset + rect.Top - OutputBox.ActualHeight / 2);
    }

    /// <summary>Busca (sem diferenciar maiúsculas) dentro de cada trecho de texto, na direção pedida.</summary>
    private static TextRange? FindInDocument(FlowDocument doc, TextPointer origin, string query, bool forward)
    {
        if (forward)
        {
            for (var pointer = origin; pointer is not null && pointer.CompareTo(doc.ContentEnd) < 0;
                 pointer = pointer.GetNextContextPosition(LogicalDirection.Forward))
            {
                if (pointer.GetPointerContext(LogicalDirection.Forward) != TextPointerContext.Text) continue;
                var run = pointer.GetTextInRun(LogicalDirection.Forward);
                var index = run.IndexOf(query, StringComparison.OrdinalIgnoreCase);
                if (index < 0) continue;
                var start = pointer.GetPositionAtOffset(index);
                return start is null ? null : new TextRange(start, start.GetPositionAtOffset(query.Length) ?? start);
            }
            return null;
        }

        for (var pointer = origin; pointer is not null && pointer.CompareTo(doc.ContentStart) > 0;
             pointer = pointer.GetNextContextPosition(LogicalDirection.Backward))
        {
            if (pointer.GetPointerContext(LogicalDirection.Backward) != TextPointerContext.Text) continue;
            var run = pointer.GetTextInRun(LogicalDirection.Backward);
            var index = run.LastIndexOf(query, StringComparison.OrdinalIgnoreCase);
            if (index < 0) continue;
            var start = pointer.GetPositionAtOffset(-run.Length + index);
            return start is null ? null : new TextRange(start, start.GetPositionAtOffset(query.Length) ?? start);
        }
        return null;
    }
}
