using System.Windows;
using FgaDashboard.App.Services;
using FgaDashboard.App.ViewModels;

namespace FgaDashboard.App;

public partial class MainWindow : Window
{
    private readonly ProcessJobRunner _jobs;

    public MainWindow(ShellViewModel shell, ProcessJobRunner jobs)
    {
        InitializeComponent();
        DataContext = shell;
        _jobs = jobs;
        Closing += MainWindow_Closing;
    }

    private void MainWindow_Closing(object? sender, System.ComponentModel.CancelEventArgs e)
    {
        // Não deixa flutter/vercel/npm órfãos rodando depois que a janela fecha
        // (o app WPF não sobrevive a restart como o server.js original — ver plano, Fase 1).
        _jobs.KillAll();
    }
}
