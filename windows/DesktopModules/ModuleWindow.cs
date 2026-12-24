using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using DesktopModules.Core;
using Forms = System.Windows.Forms;

namespace DesktopModules.Windows;

internal sealed class ModuleWindow : Window
{
    private const string ReorderItemFormat = "DesktopModules.Windows.ReorderItem";
    private const string ReorderFormat = "DesktopModules.Windows.Reorder";
    private readonly App _app;
    private readonly Module _module;
    private byte[]? _lastBackgroundImage;
    private BitmapSource? _backgroundImage;
    private readonly Scratchpad _notes;
    private readonly CardShelf _cards;
    private readonly Grid _sidebar = new();
    private readonly RowDefinition _sidebarTabsRow = new() { Height = new GridLength(30) };
    private readonly StackPanel _sidebarTabs = new() { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
    private readonly Button _scratchpadTab = new() { Content = "Scratchpad", Padding = new Thickness(7, 3, 7, 3), Margin = new Thickness(1), FontSize = 11 };
    private readonly Button _cardsTab = new() { Content = "Cards", Padding = new Thickness(7, 3, 7, 3), Margin = new Thickness(1), FontSize = 11 };
    private readonly Border _frame = new() { CornerRadius = new CornerRadius(17), BorderThickness = new Thickness(1) };
    private readonly Grid _body = new();
    private readonly DockPanel _folderBrowser = new();
    private readonly Border _folderNavigation = new() { CornerRadius = new CornerRadius(8), Padding = new Thickness(3, 0, 5, 0),
        Margin = new Thickness(0, 0, 0, 5), Visibility = Visibility.Collapsed };
    private readonly DockPanel _breadcrumbs = new();
    private readonly Button _folderBack = Visuals.IconButton("\uE72B", "Go to parent folder");
    private readonly List<string> _folderTrail = [];
    private string? _browsedFolder;
    private string? _browsedRoot;
    private string[] _breadcrumbLabels = [];
    private readonly Border _dropBadge = new() { HorizontalAlignment = HorizontalAlignment.Center,
        VerticalAlignment = VerticalAlignment.Center, CornerRadius = new CornerRadius(12), Margin = new Thickness(6),
        Background = Visuals.Brush("#F7242B40"), BorderBrush = Visuals.Brush("#40FFFFFF"),
        BorderThickness = new Thickness(1), Visibility = Visibility.Collapsed, IsHitTestVisible = false };
    private readonly TextBlock _dropDestination = new() { Foreground = Brushes.White, FontSize = 13,
        TextAlignment = TextAlignment.Center, TextWrapping = TextWrapping.Wrap, Padding = new Thickness(13, 7, 13, 7),
        TextTrimming = TextTrimming.CharacterEllipsis, MaxHeight = 54, FontWeight = FontWeights.SemiBold };
    private readonly Border _fileArea = new() { CornerRadius = new CornerRadius(10), BorderThickness = new Thickness(1),
        Background = Brushes.Transparent, AllowDrop = true };
    private readonly StackPanel _emptyState = new() { HorizontalAlignment = HorizontalAlignment.Center,
        VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBlock _emptyIcon = new() { HorizontalAlignment = HorizontalAlignment.Center,
        FontFamily = new FontFamily("Segoe Fluent Icons"), FontSize = 23, IsHitTestVisible = false };
    private readonly TextBlock _emptyNote = new() { Text = "Shortcuts only. Files stay in place.", FontSize = 11,
        TextAlignment = TextAlignment.Center, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(6, 0, 6, 4),
        Visibility = Visibility.Collapsed };
    private readonly Button _setupModeButton = new() { HorizontalAlignment = HorizontalAlignment.Center,
        Margin = new Thickness(0, 1, 0, 1), Padding = new Thickness(8, 3, 8, 3), Visibility = Visibility.Collapsed };
    private readonly Border _moveNotice = new() { VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(3),
        Padding = new Thickness(6, 3, 5, 3), BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(7),
        Visibility = Visibility.Collapsed };
    private readonly TextBlock _moveMessage = new() { FontSize = 11, VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis };
    private readonly Button _undoMove = new() { Content = "Undo", Margin = new Thickness(5, 0, 0, 0),
        Padding = new Thickness(6, 1, 6, 1) };
    private readonly DispatcherTimer _noticeTimer = new() { Interval = TimeSpan.FromSeconds(12) };
    private Guid? _noticeBatch;
    private readonly GridSplitter _divider = new() { ResizeBehavior = GridResizeBehavior.PreviousAndNext, ShowsPreview = true };
    private readonly Grid _listHeader = ListColumns();
    private readonly ListBox _files = new() { BorderThickness = new Thickness(0), Background = Brushes.Transparent,
        SelectionMode = SelectionMode.Extended };
    private readonly List<Thumb> _corners = [];
    private readonly TextBlock _title = new() { FontWeight = FontWeights.SemiBold, FontSize = 16, VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis };
    private readonly System.Windows.Shapes.Path _folder = new()
    {
        Data = Geometry.Parse("M2,15 Q2,6 11,6 L11,2 L18,9 L11,16 L11,12 Q5,11 2,15 Z"),
        Width = 17, Height = 15, Stretch = Stretch.Uniform, VerticalAlignment = VerticalAlignment.Center
    };
    private readonly System.Windows.Shapes.Path _linkedFolderIcon = new()
    {
        Data = Visuals.OutlinedFolder, Width = 17, Height = 15, StrokeThickness = 1.4, StrokeLineJoin = PenLineJoin.Round,
        Stretch = Stretch.Uniform, VerticalAlignment = VerticalAlignment.Center, Visibility = Visibility.Collapsed
    };
    private readonly TextBlock _footer = new() { FontSize = 11, VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis };
    private readonly TextBlock _linkedLabel = new() { Text = "Linked folder:", FontSize = 11,
        VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 4, 0), Visibility = Visibility.Collapsed };
    private readonly Button _folderPath = new() { BorderThickness = new Thickness(0), Background = Brushes.Transparent,
        HorizontalAlignment = HorizontalAlignment.Left, HorizontalContentAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Center,
        Padding = new Thickness(0), Cursor = Cursors.Hand, Visibility = Visibility.Collapsed };
    private readonly TextBlock _empty = new() { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center,
        TextAlignment = TextAlignment.Center, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(6, 4, 6, 4), FontSize = 13 };
    private readonly Button _listView = Visuals.IconButton("\uE8FD", "List view");
    private readonly Button _gridView = Visuals.IconButton("\uE80A", "Thumbnail view");
    private readonly Button _noteButton = Visuals.IconButton("", "Show sidebar");
    private const double StackTabHeight = ModuleStacks.TabHeight;
    private const double StackTabWidth = 110;
    private readonly RowDefinition _tabRow = new() { Height = new GridLength(0) };
    private readonly RowDefinition _headerRow = new() { Height = new GridLength(37) };
    private readonly ScrollViewer _tabBand = new() { Visibility = Visibility.Collapsed, VerticalScrollBarVisibility = ScrollBarVisibility.Disabled,
        HorizontalScrollBarVisibility = ScrollBarVisibility.Hidden, CanContentScroll = false, PanningMode = PanningMode.HorizontalOnly };
    private readonly StackPanel _tabButtons = new() { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Bottom };
    private readonly Button _addTab = Visuals.IconButton("\uE710", "Add Module to Stack");
    private (Guid Id, string Name, bool Selected, string Color, string? Theme)[] _tabIdentity = [];
    private bool _hadStack;
    private bool _settingStackFrame;
    private readonly System.Windows.Shapes.Path _noteGlyph = new()
    {
        Data = Visuals.FoldedNote, Width = 15, Height = 15, StrokeThickness = 1.4,
        Stretch = Stretch.Uniform, StrokeLineJoin = PenLineJoin.Round
    };
    private readonly Button _more = Visuals.IconButton("\uE712", "Module options");
    private string[] _snapshot = [];
    private readonly List<(string Path, Func<bool> IsVisible, Action<FolderEntry> Show)> _rows = [];
    private readonly FolderReader _reader;
    // The last listing of the browsed folder, in order and by path.
    private FolderEntry[] _entries = [];
    private readonly Dictionary<string, FolderEntry> _listing = new(StringComparer.Ordinal);
    private bool _awaitingFolder;
    private bool _sideBySide;
    private bool _layoutApplied;
    private Point? _dragStart;
    private Point _dragOffset;
    private string? _dragPath;
    private bool _dragging;
    private bool _fileDropReady;
    private string? _folderError;
    private static readonly Dictionary<(string path, long modified, int size, bool list), ImageSource> Thumbnails = [];
    internal bool AllowClose { get; set; }

    internal ModuleWindow(App app, Module module)
    {
        _app = app;
        _module = module;
        _notes = new Scratchpad(module, app.QueueSave);
        _cards = new CardShelf(module, app.QueueSave);
        _reader = new FolderReader(() => _module.Folder, VisibleRows, Show, action => Dispatcher.BeginInvoke(action));
        Title = module.Name;
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        ResizeMode = ResizeMode.NoResize;
        ShowInTaskbar = false;
        ShowActivated = false;
        MinWidth = 245;
        MinHeight = 172;
        Width = Math.Max(MinWidth, module.Width);
        Height = Math.Max(MinHeight, module.Height);
        Left = Math.Clamp(module.Left, SystemParameters.VirtualScreenLeft,
            Math.Max(SystemParameters.VirtualScreenLeft, SystemParameters.VirtualScreenLeft + SystemParameters.VirtualScreenWidth - 100));
        Top = Math.Clamp(module.Top, SystemParameters.VirtualScreenTop,
            Math.Max(SystemParameters.VirtualScreenTop, SystemParameters.VirtualScreenTop + SystemParameters.VirtualScreenHeight - 60));
        if (!SystemParameters.HighContrast)
            Resources.MergedDictionaries.Add(new ResourceDictionary { Source = new Uri("/DesktopModules;component/ModuleScroll.xaml", UriKind.Relative) });
        var shell = new Grid();
        shell.RowDefinitions.Add(_tabRow);
        shell.RowDefinitions.Add(new RowDefinition());
        _tabBand.Margin = new Thickness(12, 0, 12, 0);
        shell.Children.Add(_tabBand);
        Grid.SetRow(_frame, 1);
        shell.Children.Add(_frame);
        Content = shell;
        _hadStack = module.Stack is not null;
        var content = new Grid { Margin = new Thickness(10, 3, 10, 0) };
        content.RowDefinitions.Add(_headerRow);
        content.RowDefinitions.Add(new RowDefinition());
        content.RowDefinitions.Add(new RowDefinition { Height = new GridLength(module.CardOnly ? 0 : 33) });
        _frame.Child = content;
        BuildStackBar();
        content.Children.Add(BuildHeader());
        Grid.SetRow(_body, 1);
        content.Children.Add(_body);
        var footer = new DockPanel { Margin = new Thickness(4, 0, 2, 0) };
        foreach (bool left in new[] { false, true })
        foreach (bool top in new[] { false, true })
        {
            var template = new ControlTemplate(typeof(Thumb));
            var presenter = new FrameworkElementFactory(typeof(Border));
            presenter.SetValue(Border.BackgroundProperty, Brushes.Transparent);
            template.VisualTree = presenter;
            var handle = new Thumb
            {
                Template = template, Width = 14, Height = 14, Focusable = false,
                Cursor = left == top ? Cursors.SizeNWSE : Cursors.SizeNESW,
                HorizontalAlignment = left ? HorizontalAlignment.Left : HorizontalAlignment.Right,
                VerticalAlignment = top ? VerticalAlignment.Top : VerticalAlignment.Bottom
            };
            Grid.SetRowSpan(handle, 2);
            handle.DragDelta += (_, e) =>
            {
                if (PositionLocked) return;
                double w = Math.Max(MinWidth, ActualWidth + (left ? -e.HorizontalChange : e.HorizontalChange));
                double h = Math.Max(MinHeight, ActualHeight + (top ? -e.VerticalChange : e.VerticalChange));
                if (left) Left += ActualWidth - w;
                if (top) Top += ActualHeight - h;
                Width = w;
                Height = h;
            };
            _corners.Add(handle);
            shell.Children.Add(handle);
        }
        _folderPath.Click += (_, _) =>
        {
            if (_module.Folder is string directory)
                App.TryAction(() => WindowsShell.Open(directory), "Couldn’t open the linked folder", this);
        };
        var footerContent = new DockPanel();
        DockPanel.SetDock(_footer, Dock.Right);
        _footer.Margin = new Thickness(7, 0, 0, 0);
        footerContent.Children.Add(_footer);
        DockPanel.SetDock(_linkedLabel, Dock.Left);
        footerContent.Children.Add(_linkedLabel);
        footerContent.Children.Add(_folderPath);
        footer.Children.Add(footerContent);
        Grid.SetRow(footer, 2);
        content.Children.Add(footer);
        BuildFileArea();
        _body.Children.Add(_folderBrowser);
        _body.Children.Add(_divider);
        _body.Children.Add(_sidebar);
        _sidebar.RowDefinitions.Add(_sidebarTabsRow);
        _sidebar.RowDefinitions.Add(new RowDefinition());
        _sidebarTabs.Children.Add(_scratchpadTab);
        _sidebarTabs.Children.Add(_cardsTab);
        _sidebar.Children.Add(_sidebarTabs);
        Grid.SetRow(_notes, 1);
        Grid.SetRow(_cards, 1);
        _sidebar.Children.Add(_notes);
        _sidebar.Children.Add(_cards);
        _scratchpadTab.Click += (_, _) => SelectSidebar(false);
        _cardsTab.Click += (_, _) => SelectSidebar(true);
        _divider.DragCompleted += (_, _) =>
        {
            if (_sideBySide) _module.NoteWidth = _sidebar.ActualWidth;
            else _module.NoteHeight = _sidebar.ActualHeight;
            _app.QueueSave();
        };
        SourceInitialized += (_, _) => WindowsShell.SendBehindApps(this, restore: false);
        Deactivated += (_, _) => Dispatcher.BeginInvoke(() => WindowsShell.SendBehindApps(this, restore: false), DispatcherPriority.Background);
        Closing += (_, e) => { if (!AllowClose && !_app.Exiting) { e.Cancel = true; } };
        LocationChanged += (_, _) => SavePlacement();
        SizeChanged += (_, _) => { Reflow(); SavePlacement(); };
        PreviewKeyDown += (_, e) =>
        {
            var modifiers = Keyboard.Modifiers;
            if (e.Key == Key.Tab && (modifiers == ModifierKeys.Control || modifiers == (ModifierKeys.Control | ModifierKeys.Shift)) &&
                _app.CycleTab(_module, modifiers.HasFlag(ModifierKeys.Shift) ? -1 : 1))
            {
                e.Handled = true;
                return;
            }
            if (_files.IsKeyboardFocusWithin && _files.SelectedItem is ListBoxItem item && item.Tag is string path)
            {
                if (e.Key == Key.Space) { e.Handled = true; _app.Preview(path); }
                else if (e.Key == Key.Enter) { e.Handled = true; App.TryAction(() => OpenItem(path), "Couldn’t open", this); }
            }
        };
        AllowDrop = true;
        PreviewDragOver += (_, e) =>
        {
            if (CardDrag.Read(e.Data) is not string card) return;
            e.Effects = !_module.Cards.Contains(card) && e.AllowedEffects.HasFlag(DragDropEffects.Copy)
                ? DragDropEffects.Copy : DragDropEffects.None;
            e.Handled = true;
        };
        PreviewDrop += (_, e) =>
        {
            if (CardDrag.Read(e.Data) is not string card) return;
            e.Handled = true;
            if (!e.AllowedEffects.HasFlag(DragDropEffects.Copy) || !ModuleCards.Add(_module, card)) return;
            e.Effects = DragDropEffects.Copy;
            _cards.Rebuild();
            if (!_module.CardOnly) SelectSidebar(true);
            _app.QueueSave();
        };
        ApplyAppearance();
        UpdatePositionLock();
        Reflow();
        ReadFiles();
    }

    private void BuildStackBar()
    {
        _addTab.Click += (_, _) =>
        {
            var menu = new ContextMenu { PlacementTarget = _addTab, Placement = PlacementMode.Bottom };
            foreach (Module target in _app.StackTargets(_module)) Add(menu, target.Name, () => _app.AttachTab(_module, target));
            if (menu.Items.Count == 0) menu.Items.Add(new MenuItem { Header = "All modules are in this stack.", IsEnabled = false });
            menu.IsOpen = true;
        };
        _tabBand.Content = _tabButtons;
        _tabBand.ScrollChanged += (_, e) =>
        {
            if (e.ViewportWidthChange != 0) RevealSelectedTab();
        };
        _tabBand.PreviewMouseWheel += (_, e) =>
        {
            if (_tabBand.ScrollableWidth <= 0) return;
            _tabBand.ScrollToHorizontalOffset(_tabBand.HorizontalOffset - Math.Sign(e.Delta) * StackTabWidth);
            e.Handled = true;
        };
    }

    private void RevealSelectedTab()
    {
        if (_tabButtons.Children.OfType<Button>().FirstOrDefault(button => button.Tag is true) is Button selected)
            Dispatcher.BeginInvoke(() => selected.BringIntoView(), DispatcherPriority.Loaded);
    }

    internal void ConfigureStack(Module[] modules)
    {
        ModuleStackMembership? stack = _module.Stack;
        bool stacked = stack is not null;
        _tabRow.Height = new GridLength(stacked ? StackTabHeight : 0);
        _headerRow.Height = new GridLength(stacked ? 44 : 37);
        _frame.CornerRadius = new CornerRadius(stacked ? 15 : 17);
        _tabBand.Visibility = stacked ? Visibility.Visible : Visibility.Collapsed;
        _addTab.Visibility = _tabBand.Visibility;
        var identity = modules.Select(module => (module.Id, module.Name, module == _module, module.Color, module.Theme)).ToArray();
        if (!_tabIdentity.SequenceEqual(identity))
        {
            _tabIdentity = identity;
            _tabButtons.Children.Clear();
            foreach (Module module in modules)
            {
                bool selected = module == _module;
                Color fill = Visuals.ReadColor(module.Color);
                Brush ink = Visuals.Palette(fill, ModuleTheme.Find(module.Theme)).ink;
                Color edge = Visuals.Blend(fill, Visuals.IsDark(fill) ? Colors.White : Colors.Black, 0.33);
                var name = new StringInfo(module.Name);
                string label = name.LengthInTextElements > 10 ? name.SubstringByTextElements(0, 10) + "…" : module.Name;
                var button = new Button
                {
                    Content = new Viewbox { StretchDirection = StretchDirection.DownOnly, Child = new TextBlock { Text = label } },
                    Background = new SolidColorBrush(fill), Foreground = selected && module.Theme != null ? Accent : ink,
                    BorderBrush = new SolidColorBrush(edge),
                    BorderThickness = new Thickness(1, 1, 1, 0), Width = StackTabWidth,
                    Height = selected ? StackTabHeight : 34, Margin = new Thickness(2, 0, 2, 0),
                    VerticalAlignment = VerticalAlignment.Bottom, FontSize = 13,
                    FontWeight = selected ? FontWeights.Bold : FontWeights.Medium, ToolTip = module.Name, Tag = selected
                };
                button.Template = DividerTabTemplate;
                System.Windows.Automation.AutomationProperties.SetName(button, selected ? $"{module.Name}, selected tab" : $"{module.Name}, tab");
                button.Click += (_, _) => _app.SelectTab(module);
                EnableTabDrag(button, module, _tabButtons.Children.Count);
                _tabButtons.Children.Add(button);
            }
            RevealSelectedTab();
        }
        _settingStackFrame = true;
        try
        {
            MinHeight = stacked ? 172 + StackTabHeight : 172;
            if (stacked || _hadStack)
            {
                Width = Math.Max(MinWidth, stack?.Width ?? _module.Width);
                Height = Math.Max(MinHeight, stack?.Height ?? _module.Height);
                Left = Math.Clamp(stack?.Left ?? _module.Left, SystemParameters.VirtualScreenLeft,
                    Math.Max(SystemParameters.VirtualScreenLeft, SystemParameters.VirtualScreenLeft + SystemParameters.VirtualScreenWidth - 100));
                Top = Math.Clamp(stack?.Top ?? _module.Top, SystemParameters.VirtualScreenTop,
                    Math.Max(SystemParameters.VirtualScreenTop, SystemParameters.VirtualScreenTop + SystemParameters.VirtualScreenHeight - 60));
            }
            _hadStack = stacked;
        }
        finally { _settingStackFrame = false; }
        UpdatePositionLock();
        Reflow();
    }

    private void EnableTabDrag(Button button, Module module, int source)
    {
        const double stride = StackTabWidth + 4;
        double start = 0;
        Brush originalBorder = button.BorderBrush;
        var shadow = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 9, ShadowDepth = 2, Opacity = .5 };
        bool dragging = false;
        int Target(Point point) => point.Y < -16 || point.Y > StackTabHeight + 16 ||
            point.X < _tabBand.HorizontalOffset - 16 || point.X > _tabBand.HorizontalOffset + _tabBand.ViewportWidth + 16
            ? source : Math.Clamp((int)(point.X / stride), 0, _tabButtons.Children.Count - 1);
        button.PreviewMouseLeftButtonDown += (_, e) => start = e.GetPosition(_tabButtons).X;
        button.PreviewMouseMove += (_, e) =>
        {
            if (!button.IsMouseCaptured || e.LeftButton != MouseButtonState.Pressed) return;
            Point point = e.GetPosition(_tabButtons);
            if (!dragging && Math.Abs(point.X - start) < SystemParameters.MinimumHorizontalDragDistance) return;
            if (!dragging)
            {
                button.Cursor = Cursors.SizeWE;
                button.BorderBrush = SystemColors.HighlightBrush;
                button.BorderThickness = new Thickness(2);
                button.Effect = shadow;
                Panel.SetZIndex(button, 1);
                button.Opacity = .93;
                dragging = true;
            }
            double edge = point.X - _tabBand.HorizontalOffset;
            if (edge < 15) _tabBand.LineLeft();
            else if (edge > _tabBand.ViewportWidth - 15) _tabBand.LineRight();
            int target = Target(point);
            for (int i = 0; i < _tabButtons.Children.Count; i++)
            {
                int shift = i == source ? target - i : i > source && i <= target ? -1 : i < source && i >= target ? 1 : 0;
                _tabButtons.Children[i].RenderTransform = new TranslateTransform(i == source ? point.X - start : shift * stride, 0);
            }
        };
        button.LostMouseCapture += (_, _) =>
        {
            if (!dragging) return;
            dragging = false;
            button.Opacity = 1;
            button.ClearValue(CursorProperty);
            button.BorderBrush = originalBorder;
            button.BorderThickness = new Thickness(1, 1, 1, 0);
            button.Effect = null;
            Panel.SetZIndex(button, 0);
            foreach (UIElement tab in _tabButtons.Children) tab.RenderTransform = Transform.Identity;
        };
        button.PreviewMouseLeftButtonUp += (_, e) =>
        {
            if (!dragging) return;
            int target = Target(e.GetPosition(_tabButtons));
            e.Handled = true;
            button.ReleaseMouseCapture();
            _app.MoveTab(module, target);
        };
    }

    private static readonly ControlTemplate DividerTabTemplate = CreateDividerTabTemplate();

    private static ControlTemplate CreateDividerTabTemplate()
    {
        var border = new FrameworkElementFactory(typeof(Border));
        border.SetValue(Border.CornerRadiusProperty, new CornerRadius(10, 10, 0, 0));
        border.SetValue(Border.PaddingProperty, new Thickness(9, 1, 9, 0));
        foreach (var property in new[] { Border.BackgroundProperty, Border.BorderBrushProperty, Border.BorderThicknessProperty })
            border.SetBinding(property, new System.Windows.Data.Binding(property.Name)
            {
                RelativeSource = new System.Windows.Data.RelativeSource(System.Windows.Data.RelativeSourceMode.TemplatedParent)
            });
        var content = new FrameworkElementFactory(typeof(Grid));
        var presenter = new FrameworkElementFactory(typeof(ContentPresenter));
        presenter.SetValue(HorizontalAlignmentProperty, HorizontalAlignment.Center);
        presenter.SetValue(VerticalAlignmentProperty, VerticalAlignment.Center);
        var underline = new FrameworkElementFactory(typeof(Border), "ActiveTabUnderline");
        underline.SetValue(WidthProperty, 13d);
        underline.SetValue(HeightProperty, 2d);
        underline.SetValue(Border.CornerRadiusProperty, new CornerRadius(1));
        underline.SetValue(HorizontalAlignmentProperty, HorizontalAlignment.Center);
        underline.SetValue(VerticalAlignmentProperty, VerticalAlignment.Bottom);
        underline.SetValue(MarginProperty, new Thickness(0, 0, 0, 4));
        underline.SetValue(VisibilityProperty, Visibility.Collapsed);
        underline.SetBinding(Border.BackgroundProperty, new System.Windows.Data.Binding(nameof(Foreground))
        {
            RelativeSource = new System.Windows.Data.RelativeSource(System.Windows.Data.RelativeSourceMode.TemplatedParent)
        });
        content.AppendChild(presenter);
        content.AppendChild(underline);
        border.AppendChild(content);
        var template = new ControlTemplate(typeof(Button)) { VisualTree = border };
        var active = new Trigger { Property = TagProperty, Value = true };
        active.Setters.Add(new Setter(VisibilityProperty, Visibility.Visible, "ActiveTabUnderline"));
        template.Triggers.Add(active);
        return template;
    }

    private DockPanel BuildHeader()
    {
        var header = new DockPanel { Background = Brushes.Transparent, Margin = new Thickness(4, 0, 0, 0) };
        _more.Click += (_, _) => ShowOptions();
        _noteButton.Content = _noteGlyph;
        _noteButton.Click += (_, _) => ToggleNotes();
        if (_module.CardOnly)
        {
            _listView.Visibility = _gridView.Visibility = _noteButton.Visibility = Visibility.Collapsed;
        }
        void SwitchView(bool list)
        {
            if (_module.ListView == list) return;
            _module.ListView = list;
            RefreshFiles(true);
            _app.QueueSave();
        }
        if (TryFindResource("ViewSegment") is ControlTemplate segment)
            _listView.Template = _gridView.Template = segment;
        _listView.Click += (_, _) => SwitchView(true);
        _gridView.Click += (_, _) => SwitchView(false);
        foreach (var button in new[] { _more, _addTab, _noteButton, _gridView, _listView })
        {
            DockPanel.SetDock(button, Dock.Right);
            header.Children.Add(button);
        }
        var icon = new Grid { Margin = new Thickness(0, 0, 8, 0) };
        if (_module.CardOnly)
        {
            var cardIcon = new TextBlock { Text = "▦", FontSize = 18, VerticalAlignment = VerticalAlignment.Center,
                Foreground = Visuals.Palette(Visuals.ReadColor(_module.Color), ModuleTheme.Find(_module.Theme)).ink };
            icon.Children.Add(cardIcon);
        }
        else
        {
            icon.Children.Add(_folder);
            icon.Children.Add(_linkedFolderIcon);
        }
        DockPanel.SetDock(icon, Dock.Left);
        header.Children.Add(icon);
        header.Children.Add(_title);
        header.MouseLeftButtonDown += (_, e) =>
        {
            if (!PositionLocked && e.ButtonState == MouseButtonState.Pressed && e.Source is not Button)
                try { DragMove(); } catch (InvalidOperationException) { }
        };
        return header;
    }

    private static Grid ListColumns()
    {
        var grid = new Grid();
        grid.ColumnDefinitions.Add(new ColumnDefinition());
        var modified = new ColumnDefinition { Width = new GridLength(0) };
        grid.ColumnDefinitions.Add(modified);
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(76) });
        grid.SizeChanged += (_, e) =>
        {
            bool wide = e.NewSize.Width >= 390;
            modified.Width = new GridLength(wide ? 138 : 0);
            grid.Children[1].Visibility = wide ? Visibility.Visible : Visibility.Collapsed;
        };
        return grid;
    }

    private void BuildFileArea()
    {
        var content = new Grid { Margin = new Thickness(4) };
        var fileList = new DockPanel();
        DockPanel.SetDock(_listHeader, Dock.Top);
        _listHeader.Margin = new Thickness(6, 2, 7, 4);
        _listHeader.HorizontalAlignment = HorizontalAlignment.Left;
        _listHeader.IsHitTestVisible = false;
        foreach (string title in new[] { "Name", "Modified", "Size" })
        {
            var label = new TextBlock { Text = title, FontSize = 11, FontWeight = FontWeights.SemiBold,
                Opacity = .78, TextAlignment = title == "Name" ? TextAlignment.Left : TextAlignment.Right,
                TextTrimming = TextTrimming.CharacterEllipsis };
            Grid.SetColumn(label, _listHeader.Children.Count);
            _listHeader.Children.Add(label);
        }
        fileList.Children.Add(_listHeader);
        fileList.Children.Add(_files);
        content.Children.Add(fileList);
        _emptyState.Children.Add(_emptyIcon);
        _emptyState.Children.Add(_empty);
        _emptyState.Children.Add(_emptyNote);
        _emptyState.Children.Add(_setupModeButton);
        _setupModeButton.Click += (_, _) =>
        {
            if (_module.LinkOnFirstDrop) SetFolder(null);
            else EnableLinkOnDrop();
        };
        content.Children.Add(_emptyState);
        _dropBadge.Child = _dropDestination;
        content.Children.Add(_dropBadge);
        var noticeContent = new DockPanel();
        DockPanel.SetDock(_undoMove, Dock.Right);
        noticeContent.Children.Add(_undoMove);
        noticeContent.Children.Add(_moveMessage);
        _moveNotice.Child = noticeContent;
        content.Children.Add(_moveNotice);
        System.Windows.Automation.AutomationProperties.SetLiveSetting(_moveMessage, System.Windows.Automation.AutomationLiveSetting.Polite);
        _undoMove.Click += async (_, _) =>
        {
            if (_noticeBatch is Guid batch) await _app.UndoMoves(batch);
        };
        _noticeTimer.Tick += (_, _) =>
        {
            _noticeTimer.Stop();
            _moveNotice.Visibility = Visibility.Collapsed;
        };
        Closed += (_, _) => { _noticeTimer.Stop(); _reader.Reset(); };
        _fileArea.ContextMenu = new ContextMenu();
        AddCreationOptions(_fileArea.ContextMenu);
        _fileArea.Child = content;
        _folderNavigation.Child = _breadcrumbs;
        DockPanel.SetDock(_folderNavigation, Dock.Top);
        _folderBrowser.Children.Add(_folderNavigation);
        _folderBrowser.Children.Add(_fileArea);
        _folderBack.Click += (_, _) =>
        {
            if (_folderTrail.Count > 0) NavigateToDepth(_folderTrail.Count - 1);
        };
        _files.SetValue(ScrollViewer.HorizontalScrollBarVisibilityProperty, ScrollBarVisibility.Disabled);
        _files.SetValue(ScrollViewer.VerticalScrollBarVisibilityProperty, ScrollBarVisibility.Auto);
        _files.SetValue(ScrollViewer.CanContentScrollProperty, false);
        _files.PreviewMouseLeftButtonDown += (_, e) =>
        {
            _dragStart = e.GetPosition(_files);
            ListBoxItem? item = ItemAt(e.GetPosition(_files));
            _dragPath = item?.Tag as string;
            _dragOffset = item is null ? default : e.GetPosition(item);
            _pressedInSelection = null;
            if (item is null || !KeepsSelection(item, e.ClickCount, Keyboard.Modifiers)) return;
            // The list would select only this item now, so a drag could never carry the others.
            _pressedInSelection = item;
            item.Focus();
            e.Handled = true;
        };
        _files.PreviewMouseLeftButtonUp += (_, _) =>
        {
            if (_pressedInSelection is ListBoxItem pressed && _files.Items.Contains(pressed)) SelectOnly(pressed);
            _pressedInSelection = null;
        };
        _files.PreviewMouseMove += (_, e) =>
        {
            if (_dragging || e.LeftButton != MouseButtonState.Pressed || _dragStart is not Point start || _dragPath is not string path)
                return;
            Point point = e.GetPosition(_files);
            if (Math.Abs(point.X - start.X) < SystemParameters.MinimumHorizontalDragDistance
                && Math.Abs(point.Y - start.Y) < SystemParameters.MinimumVerticalDragDistance) return;
            var data = new DataObject();
            data.SetData(ReorderFormat, _module.Id.ToString());
            data.SetData(ReorderItemFormat, path);
            string[] selection = _files.SelectedItems.OfType<ListBoxItem>().Select(item => (string)item.Tag).ToArray();
            data.SetData(DataFormats.FileDrop, selection.Contains(path, StringComparer.OrdinalIgnoreCase) ? selection : [path]);
            _dragging = true;
            _pressedInSelection = null;
            try { DragDrop.DoDragDrop(_files, data, DragDropEffects.Move | DragDropEffects.Link); }
            finally { _dragging = false; _dragStart = null; _dragPath = null; }
        };
        _files.MouseDoubleClick += (_, e) =>
        {
            if (ItemAt(e.GetPosition(_files))?.Tag is string path)
                App.TryAction(() => OpenItem(path), "Couldn’t open the item", this);
        };
        _fileArea.PreviewDragOver += (_, e) =>
        {
            if (e.Data.GetData(DataFormats.FileDrop) is not string[] paths || paths.Length == 0) return;
            var folder = FolderAt(e, paths);
            bool reorder = folder is null && IsOwnDrag(e);
            e.Effects = reorder ? DragDropEffects.Move :
                !_fileDropReady || _app.IsMoving ? DragDropEffects.None : SafeExternalEffect(e.AllowedEffects);
            bool active = e.Effects != DragDropEffects.None;
            _fileArea.Background = active ? new SolidColorBrush(Color.FromArgb(30, 110, 140, 220)) : Brushes.Transparent;
            HighlightFolder(active ? folder : null);
            _dropBadge.VerticalAlignment = folder is null ? VerticalAlignment.Center : VerticalAlignment.Bottom;
            if (active && !reorder) _dropDestination.Text = folder?.Tag is string destination
                ? "Move into " + Path.GetFileName(destination) : DropTitle(paths);
            _dropBadge.Visibility = active && !reorder ? Visibility.Visible : Visibility.Collapsed;
            e.Handled = true;
        };
        _fileArea.PreviewDragLeave += (_, _) => ClearDropHighlight();
        _fileArea.PreviewDrop += async (_, e) =>
        {
            ClearDropHighlight();
            if (e.Data.GetData(DataFormats.FileDrop) is not string[] paths) return;
            e.Handled = true;
            if (FolderAt(e, paths)?.Tag is string subfolder)
            {
                e.Effects = SafeExternalEffect(e.AllowedEffects);
                if (e.Effects == DragDropEffects.None) return;
                if (_module.Folder is null && MessageBox.Show(this,
                    $"Move the original items into {subfolder}?", "Move originals", MessageBoxButton.OKCancel,
                    MessageBoxImage.Question, MessageBoxResult.Cancel) != MessageBoxResult.OK)
                {
                    e.Effects = DragDropEffects.None;
                    return;
                }
                await _app.DropIntoFolder(_module, subfolder, paths, DragOrigin(e));
                return;
            }
            if (IsOwnDrag(e))
            {
                Point location = e.GetPosition(_files);
                if (e.Data.GetData(ReorderItemFormat) is not string dragged) { e.Effects = DragDropEffects.None; return; }
                if (UsesFreePlacement && _files.Items.OfType<ListBoxItem>().FirstOrDefault(item => Equals(item.Tag, dragged)) is ListBoxItem source
                    && VisualTreeHelper.GetParent(source) is FreeTilePanel canvas)
                {
                    Point drop = e.GetPosition(canvas);
                    double x = Math.Clamp(drop.X - _dragOffset.X, 4, Math.Max(4, canvas.ActualWidth - source.ActualWidth - 4));
                    double y = Math.Max(4, drop.Y - _dragOffset.Y);
                    _module.IconPositions[dragged] = new IconPosition(x, y);
                    Canvas.SetLeft(source, x);
                    Canvas.SetTop(source, y);
                    canvas.InvalidateMeasure();
                    _app.QueueSave();
                    e.Effects = DragDropEffects.Move;
                    return;
                }
                if (ItemAt(location) is not ListBoxItem target || target.Tag is not string destination) return;
                Point point = e.GetPosition(target);
                bool after = _module.ListView ? point.Y > target.ActualHeight / 2 : point.X > target.ActualWidth / 2;
                _module.Reorder(_snapshot, dragged, destination, after, _browsedFolder);
                RefreshFiles(true);
                _app.QueueSave();
                return;
            }
            e.Effects = _fileDropReady && !_app.IsMoving ? SafeExternalEffect(e.AllowedEffects) : DragDropEffects.None;
            if (e.Effects != DragDropEffects.None)
            {
                await _app.Receive(_module, paths, ResolveBrowsedFolder(), DragOrigin(e));
                ReadFiles();
            }
        };
    }

    private ListBoxItem? _pressedInSelection;

    /// <summary>A plain press on one of several selected items may begin a drag of them all.</summary>
    private bool KeepsSelection(ListBoxItem item, int clicks, ModifierKeys modifiers) =>
        clicks == 1 && modifiers == ModifierKeys.None && item.IsSelected && _files.SelectedItems.Count > 1;

    private void SelectOnly(ListBoxItem item)
    {
        _files.SelectedItems.Clear();
        item.IsSelected = true;
    }

    private ListBoxItem? _folderHighlight;

    private ListBoxItem? FolderAt(DragEventArgs e, string[] paths)
    {
        if (!_fileDropReady || _app.IsMoving || ItemAt(e.GetPosition(_files)) is not ListBoxItem item ||
            item.Tag is not string path || paths.Contains(path, StringComparer.OrdinalIgnoreCase)) return null;
        Point point = e.GetPosition(item);
        double fraction = _module.ListView ? point.Y / item.ActualHeight : point.X / item.ActualWidth;
        if (fraction < .17 || fraction > .83) return null;
        if (Path.GetDirectoryName(path) is not string parent ||
            Module.BrowsingChild(parent, Path.GetFileName(path)) is null) return null;
        return item;
    }

    private void HighlightFolder(ListBoxItem? item)
    {
        if (_folderHighlight == item) return;
        if (_folderHighlight is not null) _folderHighlight.Effect = null;
        _folderHighlight = item;
        if (item is not null) item.Effect = new System.Windows.Media.Effects.DropShadowEffect
            { Color = Accent.Color, BlurRadius = 8, ShadowDepth = 0, Opacity = 1 };
    }

    private static Guid? DragOrigin(DragEventArgs e) =>
        Guid.TryParse(e.Data.GetData(ReorderFormat) as string, out Guid id) ? id : null;

    private bool IsOwnDrag(DragEventArgs e) => Equals(e.Data.GetData(ReorderFormat), _module.Id.ToString());

    private string DropTitle(string[] paths)
    {
        if (_browsedFolder is string folder)
        {
            string name = Path.GetFileName(Path.TrimEndingDirectorySeparator(folder));
            return "Move to " + (name.Length > 0 ? name : folder);
        }
        if (_module.LinkOnFirstDrop)
        {
            try { return "Link to: " + Module.FolderForDrop(paths); }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException or ArgumentException)
            { return "Drop a folder or files from one folder"; }
        }
        return paths.Length == 1 ? "Add shortcut" : "Add shortcuts";
    }

    internal void ShowMoveNotice(int count, string folder, Guid? batch)
    {
        if (count <= 0) return;
        string name = Path.GetFileName(Path.TrimEndingDirectorySeparator(folder));
        string countText = count == 1 ? "1 item" : $"{count} items";
        _moveMessage.Text = $"Moved {countText} to {(name.Length > 0 ? name : folder)}";
        _moveMessage.ToolTip = _moveMessage.Text;
        _noticeBatch = batch;
        _undoMove.Visibility = batch is null ? Visibility.Collapsed : Visibility.Visible;
        _undoMove.IsEnabled = false;
        _moveNotice.Visibility = Visibility.Visible;
        System.Windows.Automation.Peers.UIElementAutomationPeer.CreatePeerForElement(_moveMessage)?
            .RaiseAutomationEvent(System.Windows.Automation.Peers.AutomationEvents.LiveRegionChanged);
        _noticeTimer.Stop();
        _noticeTimer.Start();
    }

    internal void UpdateMoveNotice()
    {
        if (_noticeBatch is not Guid batch) return;
        _undoMove.IsEnabled = !_app.IsMoving && _app.CurrentUndoBatch == batch;
        if (!_app.IsMoving && !_undoMove.IsEnabled) _moveNotice.Visibility = Visibility.Collapsed;
    }

    private void ClearDropHighlight()
    {
        HighlightFolder(null);
        _fileArea.Background = Brushes.Transparent;
        _dropBadge.Visibility = Visibility.Collapsed;
    }

    // Only this app moves the file. Explorer must keep the original when a move fails.
    private static DragDropEffects SafeExternalEffect(DragDropEffects allowed) =>
        allowed.HasFlag(DragDropEffects.Link) ? DragDropEffects.Link :
        allowed.HasFlag(DragDropEffects.Copy) ? DragDropEffects.Copy : DragDropEffects.None;

    private ListBoxItem? ItemAt(Point point)
    {
        DependencyObject? child = _files.InputHitTest(point) as DependencyObject;
        return child is null ? null : ItemsControl.ContainerFromElement(_files, child) as ListBoxItem;
    }

    private bool UsesFreePlacement => !_module.ListView && _module.FreePlacement;

    private void Reflow(bool force = false)
    {
        if (_module.CardOnly)
        {
            _folderBrowser.Visibility = _divider.Visibility = _notes.Visibility = _sidebarTabs.Visibility = Visibility.Collapsed;
            _sidebarTabsRow.Height = new GridLength(0);
            _sidebar.Visibility = _cards.Visibility = Visibility.Visible;
            return;
        }
        bool side = Width >= 445;
        if (!force && _layoutApplied && side == _sideBySide)
        {
            if (_module.NotesOpen)
            {
                if (side) _body.ColumnDefinitions[2].Width = NoteColumnWidth();
                else _body.RowDefinitions[2].Height = NoteRowHeight();
            }
            return;
        }
        _sideBySide = side;
        _layoutApplied = true;
        _body.RowDefinitions.Clear();
        _body.ColumnDefinitions.Clear();
        Grid.SetColumn(_sidebar, 0);
        Grid.SetRow(_sidebar, 0);
        Grid.SetColumn(_divider, 0);
        Grid.SetRow(_divider, 0);
        _sidebar.Visibility = _divider.Visibility = _module.NotesOpen ? Visibility.Visible : Visibility.Collapsed;
        _notes.Visibility = _module.ShowsCards ? Visibility.Collapsed : Visibility.Visible;
        _cards.Visibility = _module.ShowsCards ? Visibility.Visible : Visibility.Collapsed;
        UpdateSidebarTabs();
        if (!_module.NotesOpen) return;
        if (side)
        {
            _body.ColumnDefinitions.Add(new ColumnDefinition { MinWidth = 138 });
            _body.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(10) });
            _body.ColumnDefinitions.Add(new ColumnDefinition { Width = NoteColumnWidth(), MinWidth = 142 });
            Grid.SetColumn(_divider, 1);
            Grid.SetColumn(_sidebar, 2);
            _divider.Width = 4;
            _divider.Height = double.NaN;
            _divider.HorizontalAlignment = HorizontalAlignment.Center;
            _divider.VerticalAlignment = VerticalAlignment.Stretch;
            _divider.ResizeDirection = GridResizeDirection.Columns;
        }
        else
        {
            _body.RowDefinitions.Add(new RowDefinition { MinHeight = 30 });
            _body.RowDefinitions.Add(new RowDefinition { Height = new GridLength(10) });
            _body.RowDefinitions.Add(new RowDefinition { Height = NoteRowHeight(), MinHeight = 52 });
            Grid.SetRow(_divider, 1);
            Grid.SetRow(_sidebar, 2);
            _divider.Width = double.NaN;
            _divider.Height = 4;
            _divider.HorizontalAlignment = HorizontalAlignment.Stretch;
            _divider.VerticalAlignment = VerticalAlignment.Center;
            _divider.ResizeDirection = GridResizeDirection.Rows;
        }
    }

    private GridLength NoteColumnWidth() => new(Math.Clamp(_module.NoteWidth, 155, Math.Max(155, Width - 175)));
    private GridLength NoteRowHeight() => new(Math.Clamp(_module.NoteHeight, 52, Math.Max(52, Height - 118)));

    private void SelectSidebar(bool cards)
    {
        if (_module.CardOnly) return;
        _module.ShowsCards = cards;
        _module.NotesOpen = true;
        _noteGlyph.Stroke = Accent;
        _noteButton.ToolTip = "Hide sidebar";
        Reflow(true);
        if (!cards) _notes.FocusEditor();
        _app.QueueSave();
    }

    private void UpdateSidebarTabs()
    {
        var palette = Visuals.Palette(Visuals.ReadColor(_module.Color), ModuleTheme.Find(_module.Theme));
        foreach (var button in new[] { _scratchpadTab, _cardsTab })
        {
            bool selected = (button == _cardsTab) == _module.ShowsCards;
            button.Background = selected ? Accent : palette.line;
            button.Foreground = selected ? (Visuals.IsDark(Accent.Color) ? Brushes.White : Brushes.Black) : palette.ink;
        }
    }

    internal void CheckCardLayout()
    {
        Reflow(true);
        if (_module.CardOnly && (_folderBrowser.Visibility != Visibility.Collapsed || _cards.Visibility != Visibility.Visible ||
            _notes.Visibility != Visibility.Collapsed || _listView.Visibility != Visibility.Collapsed || _sidebarTabs.Visibility != Visibility.Collapsed))
            throw new InvalidOperationException("Standalone card module showed file or scratchpad controls");
        if (!_module.CardOnly && _module.ShowsCards && _module.NotesOpen &&
            (_cards.Visibility != Visibility.Visible || _notes.Visibility != Visibility.Collapsed))
            throw new InvalidOperationException("Card sidebar was not selected");
        if (_cards.CardCount != _module.Cards.Count) throw new InvalidOperationException("Missing cards");
    }

    private void ToggleNotes()
    {
        if (_module.CardOnly) return;
        _module.NotesOpen = !_module.NotesOpen;
        _noteGlyph.Stroke = _module.NotesOpen ? Accent : _noteButton.Foreground;
        _noteButton.ToolTip = _module.NotesOpen ? "Hide sidebar" : "Show sidebar";
        Reflow(true);
        if (_module.NotesOpen && !_module.ShowsCards) _notes.FocusEditor();
        _app.QueueSave();
    }

    private void SavePlacement()
    {
        if (_settingStackFrame || !IsLoaded || WindowState != WindowState.Normal) return;
        if (_module.Stack is { } stack)
        {
            if (!stack.Selected) return;
            _module.Stack = stack with { Left = Left, Top = Top, Width = Width, Height = Height };
            _app.UpdateStackPlacement(_module);
        }
        else
        {
            _module.Left = Left;
            _module.Top = Top;
            _module.Width = Width;
            _module.Height = Height;
        }
        _app.QueueSave();
    }

    private bool PositionLocked => _module.Stack?.Locked ?? _module.PositionLocked;

    private void UpdatePositionLock()
    {
        foreach (var handle in _corners) handle.IsHitTestVisible = !PositionLocked;
    }

    internal void ShowSearchResult(Prompt.FileResult item)
    {
        var previous = _folderTrail.ToArray();
        ReadFiles(item.Trail, _ => ShowSearchResult(item, previous));
    }

    private void ShowSearchResult(Prompt.FileResult item, string[] previous)
    {
        if (!_snapshot.Contains(item.Path, StringComparer.OrdinalIgnoreCase))
        {
            ReadFiles(previous);
            MessageBox.Show(this, item.Path, "The item is no longer in this module");
            return;
        }
        if (!IsVisible) Show();
        if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
        WindowsShell.SendBehindApps(this, restore: true);
        Activate();
        FocusFile(Path.GetFileName(item.Path));
    }

    private SolidColorBrush Accent => !SystemParameters.HighContrast && ModuleTheme.Find(_module.Theme) is { } theme
        ? Visuals.Brush(theme.Accent) : SystemColors.HighlightBrush;

    private void UpdateViewButtons()
    {
        var palette = Visuals.Palette(Visuals.ReadColor(_module.Color), ModuleTheme.Find(_module.Theme));
        var accent = Accent;
        foreach (var button in new[] { _listView, _gridView })
        {
            bool active = (button == _listView) == _module.ListView;
            button.Background = active ? accent : palette.line;
            button.Foreground = active ? (Visuals.IsDark(accent.Color) ? Brushes.White : Brushes.Black) : palette.ink;
            System.Windows.Automation.AutomationProperties.SetItemStatus(button, active ? "Selected" : "");
        }
    }

    private void ApplyAppearance()
    {
        Color color = Visuals.ReadColor(_module.Color);
        ModuleTheme? theme = ModuleTheme.Find(_module.Theme);
        var palette = Visuals.Palette(color, theme);
        if (_lastBackgroundImage != _module.BackgroundImage)
        {
            _lastBackgroundImage = _module.BackgroundImage;
            _backgroundImage = null;
            if (_lastBackgroundImage is not null)
            {
                try
                {
                    using var stream = new MemoryStream(_lastBackgroundImage);
                    _backgroundImage = Visuals.ReadBackgroundImage(stream);
                }
                catch (Exception error) when (error is IOException or NotSupportedException or ArgumentException) { }
            }
        }
        _frame.Background = Visuals.ModuleBackground(color, _module.BackgroundStyle, _module.Transparency,
            _module.GradientStrength, _backgroundImage, theme);
        _frame.BorderBrush = palette.line;
        _fileArea.BorderBrush = palette.line;
        _folderNavigation.Background = palette.line;
        TextElement.SetForeground(_breadcrumbs, palette.ink);
        _folderBack.Foreground = palette.ink;
        TextElement.SetForeground(_listHeader, palette.ink);
        _files.Foreground = palette.ink;
        _empty.FontWeight = FontWeights.SemiBold;
        _moveNotice.Background = new SolidColorBrush(color);
        _moveNotice.BorderBrush = palette.line;
        _moveMessage.Foreground = palette.ink;
        _breadcrumbLabels = [];
        UpdateFolderBar();
        _divider.Background = palette.line;
        _folder.Fill = _linkedLabel.Foreground = _folderPath.Foreground = _title.Foreground = palette.ink;
        _linkedFolderIcon.Stroke = palette.ink;
        UpdateViewButtons();
        _notes.ApplyAppearance();
        _cards.ApplyAppearance(palette.ink);
        UpdateSidebarTabs();
        _footer.Foreground = _empty.Foreground = _emptyNote.Foreground = palette.quiet;
        _emptyIcon.Foreground = palette.ink;
        foreach (var button in new[] { _noteButton, _addTab, _more }) button.Foreground = palette.ink;
        _noteGlyph.Stroke = _module.NotesOpen ? Accent : _noteButton.Foreground;
        _noteButton.ToolTip = _module.NotesOpen ? "Hide sidebar" : "Show sidebar";
    }

    private string? ResolveBrowsedFolder()
    {
        string? folder = _module.Folder;
        foreach (string component in _folderTrail)
        {
            if (folder is null) return null;
            folder = Module.BrowsingChild(folder, component);
        }
        return folder;
    }

    private void OpenItem(string path)
    {
        if (_browsedFolder is not null &&
            string.Equals(Module.BrowsingChild(_browsedFolder, Path.GetFileName(path)), path, StringComparison.OrdinalIgnoreCase))
        {
            string[] trail = [.. _folderTrail, Path.GetFileName(path)];
            ReadFiles(trail, reading =>
            {
                if (reading.Trail.SequenceEqual(trail, StringComparer.Ordinal)) FocusFile();
                else MessageBox.Show(this, reading.Problem, "Couldn’t open the item");
            });
        }
        else WindowsShell.Open(path);
    }

    private void NavigateToDepth(int depth)
    {
        if (depth < 0 || depth >= _folderTrail.Count) return;
        string child = _folderTrail[depth];
        ReadFiles(_folderTrail.Take(depth), _ => FocusFile(child));
    }

    private void FocusFile(string? name = null, string? fullPath = null)
    {
        if (_files.Items.OfType<ListBoxItem>().FirstOrDefault(item =>
            fullPath is not null ? string.Equals((string)item.Tag, fullPath, StringComparison.OrdinalIgnoreCase) :
            name is null || string.Equals(Path.GetFileName((string)item.Tag), name, StringComparison.OrdinalIgnoreCase)) is ListBoxItem item)
        {
            _files.SelectedItem = item;
            _files.ScrollIntoView(item);
            item.Focus();
        }
        else _folderBack.Focus();
    }

    private void UpdateFolderBar()
    {
        string[] labels = _folderTrail.Count == 0 ? [] : [_module.Name, .._folderTrail];
        _folderNavigation.Visibility = labels.Length == 0 ? Visibility.Collapsed : Visibility.Visible;
        if (_breadcrumbLabels.SequenceEqual(labels, StringComparer.Ordinal)) return;
        _breadcrumbLabels = labels;
        _breadcrumbs.Children.Clear();
        if (labels.Length == 0) return;
        AppendBreadcrumb(_folderBack);
        AppendBreadcrumb(BreadcrumbButton(labels[0], () => NavigateToDepth(0)));
        if (labels.Length == 3)
        {
            AppendChevron();
            AppendBreadcrumb(BreadcrumbButton(labels[1], () => NavigateToDepth(1)));
        }
        else if (labels.Length > 3)
        {
            AppendChevron();
            Button parents = BreadcrumbButton("…", () => ShowFolderAncestors());
            parents.ToolTip = "Parent folders";
            System.Windows.Automation.AutomationProperties.SetName(parents, "Parent folders");
            AppendBreadcrumb(parents);
        }
        AppendChevron();
        _breadcrumbs.Children.Add(new TextBlock { Text = labels[^1], ToolTip = labels[^1],
            TextTrimming = TextTrimming.CharacterEllipsis, FontWeight = FontWeights.SemiBold,
            VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(4, 0, 0, 0) });
    }

    private void AppendBreadcrumb(UIElement part)
    {
        DockPanel.SetDock(part, Dock.Left);
        _breadcrumbs.Children.Add(part);
    }

    private void AppendChevron() => AppendBreadcrumb(new TextBlock { Text = "›", VerticalAlignment = VerticalAlignment.Center });

    private Button BreadcrumbButton(string name, Action go)
    {
        var button = new Button { Content = new TextBlock { Text = name, TextTrimming = TextTrimming.CharacterEllipsis },
            BorderThickness = new Thickness(0), Background = Brushes.Transparent, Padding = new Thickness(5, 0, 5, 0),
            MaxWidth = _folderTrail.Count == 1 ? 106 : 66, Height = 27, Cursor = Cursors.Hand, ToolTip = "Go to " + name, Foreground = TextElement.GetForeground(_breadcrumbs) };
        button.Click += (_, _) => go();
        return button;
    }

    private void ShowFolderAncestors()
    {
        var anchor = _breadcrumbs.Children.OfType<Button>().Last();
        var menu = new ContextMenu { PlacementTarget = anchor, Placement = PlacementMode.Bottom };
        for (int depth = 1; depth < _folderTrail.Count; depth++)
        {
            int destination = depth;
            Add(menu, _folderTrail[depth - 1], () => NavigateToDepth(destination));
        }
        menu.IsOpen = true;
    }

    /// <summary>Looks for changes in the background, on a timer.</summary>
    internal void CheckFiles()
    {
        if (_module.Folder is null) RefreshFiles();
        else _cards.Tick();
        if (!_module.CardOnly) _reader.Check();
    }

    /// <summary>Lists the linked folder again in the background. <paramref name="then"/> runs once the result is showing.</summary>
    internal void ReadFiles(IEnumerable<string>? trail = null, Action<FolderReading>? then = null)
    {
        if (_module.CardOnly) return;
        if (_module.Folder is null || FollowLinkedFolder()) RefreshFiles();
        _reader.Read(trail, then);
    }

    /// <summary>Starts over when the module links to a different folder.</summary>
    private bool FollowLinkedFolder()
    {
        if (string.Equals(_browsedRoot, _module.Folder, StringComparison.OrdinalIgnoreCase)) return false;
        _browsedRoot = _module.Folder;
        _browsedFolder = null;
        _folderTrail.Clear();
        _entries = [];
        _listing.Clear();
        _reader.Reset();
        _awaitingFolder = _module.Folder is not null;
        return true;
    }

    private void Show(FolderReading reading)
    {
        if (_module.Folder is not null && reading.Entries is { } entries)
        {
            _awaitingFolder = false;
            _browsedFolder = reading.Folder;
            _folderTrail.Clear();
            _folderTrail.AddRange(reading.Trail);
            _entries = entries;
            _listing.Clear();
            foreach (FolderEntry entry in entries) _listing[entry.Path] = entry;
            RefreshFiles();
        }
        foreach (var row in _rows)
            if (reading.Details.TryGetValue(row.Path, out FolderEntry? entry)) row.Show(entry);
    }

    /// <summary>Follows a disposable linked folder through the background reader.</summary>
    internal static void CheckLinkedFolder(App app)
    {
        string root = Directory.CreateTempSubdirectory("DesktopModules-").FullName;
        try
        {
            string album = Directory.CreateDirectory(Path.Combine(root, "Album")).FullName;
            File.WriteAllText(Path.Combine(album, "Cover.txt"), "cover");
            var window = new ModuleWindow(app, new Module { Name = "Files", Folder = root, ListView = true });
            void Wait(string step, Func<bool> done)
            {
                var clock = System.Diagnostics.Stopwatch.StartNew();
                while (!done())
                {
                    if (clock.Elapsed > TimeSpan.FromSeconds(20)) throw new InvalidOperationException("Linked folder check failed: " + step);
                    window.Dispatcher.Invoke(() => { }, DispatcherPriority.Background);
                    System.Threading.Thread.Sleep(5);
                }
            }
            bool Lists(params string[] names) => window._snapshot.Select(path => Path.GetFileName(path)!).SequenceEqual(names);
            if (window._fileDropReady || window._emptyState.Visibility == Visibility.Visible)
                throw new InvalidOperationException("The folder should not look empty before it has been read.");
            Wait("first reading", () => Lists("Album") && window._fileDropReady);
            File.WriteAllText(Path.Combine(root, "Notes.txt"), "notes");
            Wait("new file", () => { window.CheckFiles(); return Lists("Album", "Notes.txt"); });
            window.OpenItem(album);
            Wait("open subfolder", () => Lists("Cover.txt") && window._folderTrail.SequenceEqual(["Album"]));
            window.NavigateToDepth(0);
            Wait("return to parent", () => Lists("Album", "Notes.txt") && window._folderTrail.Count == 0);
            ListBoxItem[] rows = window._files.Items.OfType<ListBoxItem>().ToArray();
            if (rows.Length != 2 || window.KeepsSelection(rows[0], 1, ModifierKeys.None))
                throw new InvalidOperationException("An unselected item shouldn't hold the selection.");
            window._files.SelectAll();
            if (!window.KeepsSelection(rows[0], 1, ModifierKeys.None) || window.KeepsSelection(rows[0], 1, ModifierKeys.Control) ||
                window.KeepsSelection(rows[0], 2, ModifierKeys.None))
                throw new InvalidOperationException("Pressing a selected item should keep the others for a drag.");
            window.SelectOnly(rows[0]);
            if (window._files.SelectedItems.Count != 1 || window.KeepsSelection(rows[0], 1, ModifierKeys.None))
                throw new InvalidOperationException("A click should select one item.");
            Directory.Delete(root, true);
            Wait("missing folder", () => { window.CheckFiles(); return !window._fileDropReady && Lists(); });
            window.AllowClose = true;
            window.Close();
        }
        finally { if (Directory.Exists(root)) Directory.Delete(root, true); }
    }

    private string[] VisibleRows() => !IsVisible ? [] : _rows.Where(row => row.IsVisible()).Select(row => row.Path).ToArray();

    /// <summary>Draws the items that are already known, without touching the disk for a linked folder.</summary>
    internal void RefreshFiles(bool force = false)
    {
        _cards.Tick();
        if (_module.CardOnly)
        {
            _title.Text = Title = _module.Name;
            return;
        }
        if (FollowLinkedFolder() && _module.Folder is not null) _reader.Read();
        string[] items = _module.Folder is null ? _module.Items() : _module.Arrange(_entries, _browsedFolder);
        string? folderError = _module.Folder is null || _awaitingFolder || _browsedFolder is not null ? null : "Linked folder unavailable";
        UpdateFolderBar();
        _fileDropReady = folderError is null && !_awaitingFolder;
        _title.Text = _module.Name;
        Title = _module.Name;
        bool shortcuts = _module.Folder is null && !_module.LinkOnFirstDrop;
        _folder.Visibility = shortcuts ? Visibility.Visible : Visibility.Collapsed;
        _linkedFolderIcon.Visibility = shortcuts ? Visibility.Collapsed : Visibility.Visible;
        _folder.ToolTip = "Shortcuts";
        _linkedFolderIcon.ToolTip = _module.Folder ?? "Link a folder";
        UpdateViewButtons();
        string count = _awaitingFolder ? "…" : items.Length == 1 ? "1 item" : $"{items.Length} items";
        _footer.Text = count;
        _footer.Margin = _module.Folder is null ? new Thickness(0) : new Thickness(7, 0, 0, 0);
        DockPanel.SetDock(_footer, _module.Folder is null ? Dock.Left : Dock.Right);
        _linkedLabel.Visibility = _folderPath.Visibility = _module.Folder is null ? Visibility.Collapsed : Visibility.Visible;
        if (_module.Folder is string directory)
        {
            string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
            string relative = Path.GetRelativePath(desktop, directory);
            string label = relative.StartsWith("..") || Path.IsPathRooted(relative) ? directory : Path.Combine("Desktop", relative);
            _folderPath.Content = new TextBlock { Text = label, TextTrimming = TextTrimming.CharacterEllipsis,
                FontSize = 11, TextDecorations = TextDecorations.Underline };
            _folderPath.ToolTip = directory + "\n" + count;
            _folderPath.IsEnabled = folderError is null;
            System.Windows.Automation.AutomationProperties.SetName(_folderPath, "Open linked folder, " + directory);
        }
        _emptyState.Visibility = items.Length == 0 && !_awaitingFolder ? Visibility.Visible : Visibility.Collapsed;
        if (items.Length == 0) UpdateEmptyState(folderError);
        _listHeader.Visibility = items.Length > 0 && _module.ListView ? Visibility.Visible : Visibility.Collapsed;
        _files.Visibility = items.Length == 0 ? Visibility.Collapsed : Visibility.Visible;
        if (!force && folderError == _folderError && items.SequenceEqual(_snapshot, StringComparer.Ordinal))
        {
            return;
        }
        _rows.Clear();
        _folderError = folderError;
        _snapshot = items;
        var panel = new FrameworkElementFactory(_module.ListView ? typeof(StackPanel) : UsesFreePlacement ? typeof(FreeTilePanel) : typeof(WrapPanel));
        _files.ItemsPanel = new ItemsPanelTemplate(panel);
        var selected = _files.SelectedItems.OfType<ListBoxItem>().Select(item => (string)item.Tag)
            .ToHashSet(StringComparer.OrdinalIgnoreCase);
        _files.Items.Clear();
        foreach (string path in items)
        {
            var item = BuildItem(path);
            _files.Items.Add(item);
            if (selected.Contains(path)) item.IsSelected = true;
        }
    }

    private ListBoxItem BuildItem(string path)
    {
        FolderEntry entry = _listing.GetValueOrDefault(path) ?? FolderEntry.For(path);
        bool list = _module.ListView;
        double scale = Math.Clamp(_module.IconSize, 60, 160) / 100.0;
        double renderSize = (list ? 21 : 64) * scale;
        ModuleTheme? theme = ModuleTheme.Find(_module.Theme);
        var foreground = Visuals.Palette(Visuals.ReadColor(_module.Color), theme).ink;
        var icon = new Image { Width = renderSize, Height = renderSize, Stretch = Stretch.Uniform,
            Margin = list ? new Thickness(0, 0, 7, 0) : new Thickness(0, 2, 0, 5) };
        var symbol = new TextBlock { Text = entry.IsFolder ? "\uE8B7" : "\uE8A5", FontFamily = new FontFamily("Segoe Fluent Icons"),
            FontSize = renderSize * .72, Foreground = foreground,
            HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center, IsHitTestVisible = false };
        var iconCell = new Grid { Width = renderSize + (list ? 7 : 0), Height = renderSize + (list ? 0 : 7) };
        iconCell.Children.Add(symbol);
        iconCell.Children.Add(icon);
        var name = new TextBlock { Text = Path.GetFileName(path), Foreground = foreground, TextTrimming = TextTrimming.CharacterEllipsis,
            VerticalAlignment = VerticalAlignment.Center, TextAlignment = list ? TextAlignment.Left : TextAlignment.Center };
        Panel contents;
        var accent = Accent;
        var tint = accent.Clone();
        tint.Opacity = .15;
        var item = new ListBoxItem { BorderBrush = accent, Background = tint, Tag = path, ToolTip = path, Template = Visuals.FileSelection,
            Foreground = foreground, HorizontalContentAlignment = HorizontalAlignment.Stretch };
        if (list)
        {
            var row = ListColumns();
            row.Margin = new Thickness(3, 0, 4, 0);
            if (_files.Items.Count == 0)
                row.SizeChanged += (_, e) => _listHeader.Width = e.NewSize.Width;
            TextBlock Column() => new() { FontSize = 11,
                Foreground = foreground, Opacity = .8, VerticalAlignment = VerticalAlignment.Center,
                TextAlignment = TextAlignment.Right, TextTrimming = TextTrimming.CharacterEllipsis };
            var bytes = Column();
            var date = Column();
            void ShowDetails(FolderEntry file)
            {
                var (size, modified) = ModuleItems.Details(file);
                if (bytes.Text == size && date.Text == modified) return;
                bytes.Text = size;
                date.Text = modified;
                item.ToolTip = path + "\n" + size + " · Modified " + modified;
            }
            ShowDetails(entry);
            _rows.Add((path, () =>
            {
                if (!row.IsVisible) return false;
                double y = row.TranslatePoint(new Point(), _files).Y;
                return y >= -row.ActualHeight && y <= _files.ActualHeight;
            }, ShowDetails));
            var file = new DockPanel();
            file.Children.Add(iconCell);
            file.Children.Add(name);
            Grid.SetColumn(date, 1);
            Grid.SetColumn(bytes, 2);
            row.Children.Add(file);
            row.Children.Add(date);
            row.Children.Add(bytes);
            contents = row;
        }
        else
        {
            var tiles = new StackPanel { Margin = new Thickness(3), Width = Math.Max(65, renderSize + 13) };
            tiles.Children.Add(iconCell);
            tiles.Children.Add(name);
            contents = tiles;
        }
        item.Content = contents;
        if (UsesFreePlacement && _module.IconPositions.TryGetValue(path, out IconPosition? position))
        {
            Canvas.SetLeft(item, position.X);
            Canvas.SetTop(item, position.Y);
        }
        item.ContextMenu = new ContextMenu();
        item.ContextMenuOpening += (_, _) =>
        {
            if (!item.IsSelected)
            {
                _files.SelectedItems.Clear();
                item.IsSelected = true;
            }
            string[] selection = _files.SelectedItems.OfType<ListBoxItem>().Select(row => (string)row.Tag).ToArray();
            BuildFileMenu(item.ContextMenu, path, selection);
        };
        item.ContextMenuOpening += (_, _) => item.IsSelected = true;
        item.Loaded += async (_, _) => await LoadIcon(entry, list, (int)Math.Ceiling(renderSize * 2), icon, symbol);
        return item;
    }

    private static async Task LoadIcon(FolderEntry entry, bool list, int pixels, Image icon, TextBlock symbol)
    {
        string path = entry.Path;
        try
        {
            var key = (path, entry.Modified?.Ticks ?? 0, pixels, list);
            if (!Thumbnails.TryGetValue(key, out ImageSource? image))
            {
                image = await Task.Run(() => WindowsShell.Thumbnail(path, pixels, list));
                if (image is not null)
                {
                    if (Thumbnails.Count >= 256) Thumbnails.Clear();
                    Thumbnails[key] = image;
                }
            }
            if (image is not null) { icon.Source = image; symbol.Visibility = Visibility.Collapsed; }
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or System.Runtime.InteropServices.COMException) { }
    }

    private void BuildFileMenu(ContextMenu menu, string path, string[] selection)
    {
        menu.Items.Clear();
        AddCreationOptions(menu);
        menu.Items.Add(new Separator());
        var targets = _app.TransferTargets(_module).ToArray();
        if (targets.Length > 0)
        {
            var move = new MenuItem { Header = "Move or Add to Module" };
            foreach (Module target in targets)
            {
                string verb = target.Folder is not null ? "Move files to" : _module.Folder is null ? "Move shortcuts to" : "Add shortcuts to";
                var destination = new MenuItem { Header = $"{verb} {target.Name}" };
                destination.Click += async (_, _) => await _app.Transfer(_module, target, selection);
                move.Items.Add(destination);
            }
            menu.Items.Add(move);
        }
        if (_module.Folder is not null)
        {
            var desktop = new MenuItem { Header = "Move to Desktop" };
            desktop.Click += async (_, _) => await _app.Transfer(_module, null, selection);
            menu.Items.Add(desktop);
        }
        if (selection.Length > 1)
        {
            Add(menu, $"Move {selection.Length} Items to Recycle Bin", () => Recycle(selection));
            if (_module.Folder is null) Add(menu, $"Remove {selection.Length} Shortcuts", () => RemoveShortcuts(selection));
            return;
        }
        Add(menu, "Preview", () => _app.Preview(path));
        Add(menu, "Open", () => OpenItem(path));
        Add(menu, "Show in File Explorer", () => WindowsShell.Reveal(path));
        menu.Items.Add(new Separator());
        Add(menu, _module.Folder is null ? "Rename Original…" : "Rename…", () => RenameItem(path));
        Add(menu, _module.Folder is null ? "Move Original to Recycle Bin" : "Move to Recycle Bin", () => Recycle([path]));
        if (_module.Folder is null)
        {
            menu.Items.Add(new Separator());
            Add(menu, "Remove Shortcut", () => RemoveShortcuts([path]));
        }
    }

    private void Recycle(string[] paths)
    {
        if (_app.IsMoving) return;
        string label = paths.Length == 1 ? $"“{Path.GetFileName(paths[0])}”" : $"{paths.Length} items";
        if (MessageBox.Show(this, $"Move {label} to the Recycle Bin?", "Desktop Modules",
            MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
        var failures = new List<string>();
        foreach (string path in paths)
        {
            try
            {
                WindowsShell.Recycle(path);
                _module.Shortcuts.Remove(path);
                _module.OrderFor(_browsedFolder).Remove(Path.GetFileName(path));
                _module.IconPositions.Remove(path);
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException or OperationCanceledException
                or System.ComponentModel.Win32Exception or ArgumentException)
            {
                failures.Add($"{Path.GetFileName(path)}: {error.Message}");
            }
        }
        _app.QueueSave();
        ReadFiles();
        if (failures.Count > 0) MessageBox.Show(this, string.Join("\n", failures), "Some items couldn’t be recycled");
    }

    private void RemoveShortcuts(string[] paths)
    {
        var removed = paths.ToHashSet(StringComparer.OrdinalIgnoreCase);
        _module.Shortcuts.RemoveAll(removed.Contains);
        foreach (string path in removed) _module.IconPositions.Remove(path);
        _app.QueueSave();
        RefreshFiles(true);
    }

    private void RenameItem(string path)
    {
        if (_app.IsMoving) return;
        string old = Path.GetFileName(path);
        string? name = Prompt.Text("Rename Item", "Name", old, this);
        if (name is null || name == old) return;
        string renamed = FileMoves.Rename(path, name);
        int shortcut = _module.Shortcuts.IndexOf(path);
        if (shortcut >= 0) _module.Shortcuts[shortcut] = renamed;
        var folderOrder = _module.OrderFor(_browsedFolder);
        int order = folderOrder.IndexOf(old);
        if (order >= 0) folderOrder[order] = Path.GetFileName(renamed);
        if (_module.IconPositions.Remove(path, out IconPosition? point)) _module.IconPositions[renamed] = point;
        _app.QueueSave();
        ReadFiles();
    }

    private void ShowOptions()
    {
        var menu = new ContextMenu { PlacementTarget = _more, Placement = PlacementMode.Bottom };
        Add(menu, "Rename Module…", () =>
        {
            string? name = Prompt.Text("Rename Module", "Name", _module.Name, this);
            if (string.IsNullOrWhiteSpace(name)) return;
            _module.Name = name.Trim(); _app.QueueSave(); RefreshFiles(); _app.SyncStackWindows();
        });
        var attach = new MenuItem { Header = _module.Stack is null ? "Stack With Module" : "Add Module to Stack" };
        foreach (Module target in _app.StackTargets(_module))
        {
            var item = new MenuItem { Header = target.Name };
            item.Click += (_, _) => _app.AttachTab(_module, target);
            attach.Items.Add(item);
        }
        if (attach.Items.Count > 0) menu.Items.Add(attach);
        if (_module.Stack is not null) Add(menu, "Detach Tab", () => _app.DetachTab(_module));
        Add(menu, "Appearance…", () =>
        {
            string color = _module.Color;
            string? theme = _module.Theme;
            int iconSize = _module.IconSize;
            Prompt.Appearance(_module, this, () =>
            {
                bool colorsChanged = color != _module.Color || theme != _module.Theme;
                ApplyAppearance();
                if (colorsChanged || iconSize != _module.IconSize)
                {
                    color = _module.Color;
                    theme = _module.Theme;
                    iconSize = _module.IconSize;
                    RefreshFiles(true);
                }
                if (colorsChanged && _module.Stack is not null) _app.SyncStackWindows();
                _app.QueueSave();
            });
        });
        Add(menu, "Save as Theme…", () => _app.SaveTheme(_module, this));
        var saved = new MenuItem { Header = "Saved Themes" };
        foreach (SavedModuleTheme preset in _app.SavedThemes)
        {
            var item = new MenuItem { Header = preset.Name };
            item.Click += (_, _) =>
            {
                preset.ApplyTo(_module);
                ApplyAppearance();
                RefreshFiles(true);
                if (_module.Stack is not null) _app.SyncStackWindows();
                _app.QueueSave();
            };
            saved.Items.Add(item);
        }
        if (saved.Items.Count > 0) menu.Items.Add(saved);
        Add(menu, PositionLocked ? "Unlock Module Position" : "Lock Module Position", () =>
        {
            if (_module.Stack is { } stack)
            {
                _module.Stack = stack with { Locked = !stack.Locked };
                _app.UpdateStackPlacement(_module);
            }
            else _module.PositionLocked = !_module.PositionLocked;
            UpdatePositionLock();
            _app.QueueSave();
        });
        var addCard = new MenuItem { Header = _module.CardOnly ? "Add Card" : "Add Sidebar Card" };
        foreach (string card in ModuleCards.Available.Where(card => !_module.Cards.Contains(card)))
        {
            var item = new MenuItem { Header = card };
            item.Click += (_, _) =>
            {
                if (!ModuleCards.Add(_module, card)) return;
                _cards.Rebuild();
                if (!_module.CardOnly) SelectSidebar(true);
                _app.QueueSave();
            };
            addCard.Items.Add(item);
        }
        if (addCard.Items.Count > 0) menu.Items.Add(addCard);
        if (!_module.CardOnly)
        {
            Add(menu, _module.FreePlacement ? "Use Thumbnail Grid" : "Freely Place Thumbnails", () =>
            {
                _module.FreePlacement = !_module.FreePlacement;
                _module.ListView = false;
                RefreshFiles(true);
                _app.QueueSave();
            });
            Add(menu, _module.NotesOpen ? "Hide Sidebar" : "Show Sidebar", ToggleNotes);
            menu.Items.Add(new Separator());
            AddCreationOptions(menu);
            menu.Items.Add(new Separator());
            if (_module.Folder is not null) Add(menu, "Open Linked Folder", () => WindowsShell.Open(_module.Folder));
            Add(menu, _module.Folder is null ? "Link to Folder…" : "Change Linked Folder…", ChooseFolder);
            if (_module.Folder is not null) Add(menu, "Unlink Folder", () => SetFolder(null));
            else if (_module.LinkOnFirstDrop) Add(menu, "Use Shortcuts", () => SetFolder(null));
            else if (_module.Shortcuts.Count == 0) Add(menu, "Use a Linked Folder", EnableLinkOnDrop);
        }
        menu.Items.Add(new Separator());
        Add(menu, "Remove Module…", () => _app.RemoveModule(_module));
        menu.IsOpen = true;
    }

    private void UpdateEmptyState(string? folderError)
    {
        bool linked = _module.Folder is not null;
        bool linking = _module.LinkOnFirstDrop;
        _setupModeButton.Visibility = linked ? Visibility.Collapsed : Visibility.Visible;
        _emptyNote.Visibility = linked || linking ? Visibility.Collapsed : Visibility.Visible;
        System.Windows.Automation.AutomationProperties.SetName(_emptyIcon,
            linked ? "Linked folder" : linking ? "Folder linking" : "Shortcuts");
        if (linked)
        {
            _emptyIcon.Text = folderError is null ? "\uE896" : "\uE7BA";
            _empty.Text = folderError ?? "Drop files here to move them";
        }
        else
        {
            _emptyIcon.Text = linking ? "\uE8B7" : "\uE71B";
            _empty.Text = linking ? "Drop a file or folder to link its location" : "Drop files or folders";
            _setupModeButton.Content = linking ? "Use Shortcuts" : "Use a Linked Folder";
        }
    }

    private void EnableLinkOnDrop()
    {
        if (_app.IsMoving) return;
        _module.LinkOnFirstDrop = true;
        RefreshFiles();
        _app.QueueSave();
    }

    private void AddCreationOptions(ContextMenu menu)
    {
        Add(menu, "New Folder…", () => CreateItem(true));
        Add(menu, "New Text File…", () => CreateItem(false));
    }

    private void CreateItem(bool directory)
    {
        if (_app.IsMoving) return;
        string parent;
        if (_module.Folder is null)
        {
            using var picker = new Forms.FolderBrowserDialog { Description = "Choose where to create the item. This module will keep a shortcut.",
                InitialDirectory = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory) };
            if (picker.ShowDialog() != Forms.DialogResult.OK) return;
            parent = picker.SelectedPath;
        }
        else parent = ResolveBrowsedFolder() ?? throw new DirectoryNotFoundException("Folder unavailable.");
        string? name = Prompt.Text(directory ? "New Folder" : "New Text File", "Create in " + parent,
            directory ? "Untitled Folder" : "Untitled.txt", this);
        if (name is null) return;
        string path = ModuleItems.Create(parent, name, directory);
        if (_module.Folder is null) _module.AddShortcuts([path]);
        ReadFiles(then: _ => FocusFile(Path.GetFileName(path), path));
        _app.QueueSave();
    }

    private void ChooseFolder()
    {
        string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
        using var dialog = new Forms.FolderBrowserDialog { InitialDirectory = desktop, ShowNewFolderButton = true,
            Description = "Choose a folder to link to this module" };
        if (dialog.ShowDialog() != Forms.DialogResult.OK) return;
        _ = Directory.EnumerateFileSystemEntries(dialog.SelectedPath).FirstOrDefault();
        SetFolder(dialog.SelectedPath);
    }

    private void SetFolder(string? path)
    {
        if (_app.IsMoving) return;
        _module.SetFolder(path);
        ReadFiles();
        _app.QueueSave();
    }

    private void Add(ContextMenu menu, string title, Action action)
    {
        var item = new MenuItem { Header = title };
        item.Click += (_, _) => App.TryAction(action, "Desktop Modules", this);
        menu.Items.Add(item);
    }
}
