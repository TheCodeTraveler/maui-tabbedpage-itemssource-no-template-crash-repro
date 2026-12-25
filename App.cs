namespace Repro;

public static class MauiProgram
{
	public static MauiApp CreateMauiApp() => MauiApp.CreateBuilder().UseMauiApp<App>().Build();
}

public class App : Application
{
	// CI picks the case; a plain run shows the bug
	public static string Case { get; set; } = Environment.GetEnvironmentVariable("REPRO_CASE") ?? "bug";

	protected override Window CreateWindow(IActivationState? activationState)
	{
		ReproLog.Write($"case={Case} START");
		var tabbedPage = CreateTabbedPage(Case);
		tabbedPage.Loaded += async (_, _) =>
		{
			ReproLog.Write($"case={Case} LOADED {Describe(tabbedPage)}");
			await Task.Delay(TimeSpan.FromSeconds(5));
			ReproLog.Write($"case={Case} ALIVE after 5 s");
		};

		return new Window(tabbedPage);
	}

	static TabbedPage CreateTabbedPage(string reproCase)
	{
		string[] items = ["One", "Two"];

		return reproCase switch
		{
			"bug" => new TabbedPage { ItemsSource = items },
			"control" => new TabbedPage { ItemTemplate = new DataTemplate(CreateItemPage), ItemsSource = items },
			"fix" => new FixedTabbedPage { ItemsSource = items },
			_ => throw new ArgumentException($"Unknown case: {reproCase}")
		};
	}

	static ContentPage CreateItemPage()
	{
		var page = new ContentPage();
		page.SetBinding(Page.TitleProperty, static (string item) => item);

		return page;
	}

	static string Describe(TabbedPage tabbedPage) =>
		string.Join(", ", tabbedPage.Children.Select(static page => $"{page.GetType().Name} '{page.Title}'"));
}

// The possible fix for CreateDefault, applied from app code
public class FixedTabbedPage : TabbedPage
{
	protected override Page CreateDefault(object item) => new ContentPage { Title = item?.ToString() };
}

public static class ReproLog
{
	public static void Write(string message)
	{
#if ANDROID
		Android.Util.Log.Info("TABBEDREPRO", $"TABBEDREPRO {message}");
#else
		Console.WriteLine($"TABBEDREPRO {message}");
#endif
	}
}
