using System.Windows;
using GrillFlow.Core.Models;

namespace GrillFlow.App.Views;

public sealed record IngredientGroupEditorResult(string Name, string? ParentId, bool ComposesCmv);

/// <summary>Cadastro de grupo: descrição, subgrupo de (pai) e se compõe o CMV.</summary>
public partial class IngredientGroupEditorWindow : Window
{
    private sealed record ParentOption(string? Id, string Label);

    public IngredientGroupEditorResult? Result { get; private set; }

    /// <param name="existing">Grupo em edição (null = novo).</param>
    /// <param name="parentId">Pai pré-selecionado ao criar um subgrupo.</param>
    /// <param name="options">Árvore achatada com todos os grupos.</param>
    public IngredientGroupEditorWindow(IngredientGroup? existing, string? parentId, IReadOnlyList<IngredientGroupRow> options)
    {
        InitializeComponent();

        // Ao editar, o grupo e seus descendentes não podem ser o novo pai (evita ciclo).
        var blocked = existing is null
            ? new HashSet<string>()
            : IngredientGroupTree.SelfAndDescendants(options.Select(o => o.Group), existing.Id);

        var list = new List<ParentOption> { new(null, "(nenhum — grupo principal)") };
        list.AddRange(options.Where(o => !blocked.Contains(o.Group.Id)).Select(o => new ParentOption(o.Group.Id, o.Path)));
        ParentBox.ItemsSource = list;
        ParentBox.DisplayMemberPath = nameof(ParentOption.Label);
        var wanted = existing?.ParentId ?? parentId;
        ParentBox.SelectedItem = list.FirstOrDefault(p => p.Id == wanted) ?? list[0];

        if (existing is not null)
        {
            SubtitleText.Text = $"Editando: {existing.Name}";
            NameBox.Text = existing.Name;
            CmvBox.IsChecked = existing.ComposesCmv;
        }
        else if (wanted is not null)
        {
            SubtitleText.Text = "Novo subgrupo";
        }

        Loaded += (_, _) => { NameBox.Focus(); NameBox.SelectAll(); };
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        var name = System.Text.RegularExpressions.Regex.Replace(NameBox.Text ?? "", @"\s+", " ").Trim();
        if (name.Length == 0) { ErrorText.Text = "Informe a descrição do grupo."; return; }
        var parent = (ParentBox.SelectedItem as ParentOption)?.Id;
        Result = new IngredientGroupEditorResult(name, parent, CmvBox.IsChecked == true);
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
