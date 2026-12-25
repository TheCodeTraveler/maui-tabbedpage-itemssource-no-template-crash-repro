# .NET MAUI: a TabbedPage with ItemsSource and no ItemTemplate crashes the app

```csharp
new TabbedPage { ItemsSource = new[] { "One", "Two" } }
```

With no `ItemTemplate`, the app crashes on iOS, Android and Mac Catalyst:

```
System.InvalidCastException: Unable to cast object of type 'Microsoft.Maui.Controls.Page' to type 'Microsoft.Maui.IContentView'.
```

Issue: https://github.com/dotnet/maui/issues/42438

`TabbedPage.CreateDefault` returns a `new Page()`, and the page handler needs an `IContentView`, which `Page` isn't.

## Run it

With a .NET 11 SDK and the .NET MAUI workload:

```sh
dotnet build -t:Run -f net11.0-android
dotnet run -f net11.0-ios --device <simulator udid>
dotnet run -f net11.0-maccatalyst
```

This runs the `bug` case. CI and the scripts in `ci/` pick the other cases with the `REPRO_CASE` environment variable (iOS, Mac Catalyst) or the `case` intent extra (Android).

## Results

| Case | Code | iOS | Android | Mac Catalyst |
| --- | --- | --- | --- | --- |
| `bug` | `ItemsSource`, no `ItemTemplate` | **Crashes** | **Crashes** | **Crashes** |
| `control` | `ItemsSource` and an `ItemTemplate` that creates a `ContentPage` | Runs | Runs | Runs |
| `fix` | `ItemsSource`, and a subclass whose `CreateDefault` returns a `ContentPage` | Runs | Runs | Runs |

The workflow runs the three cases on an iOS simulator and an Android emulator, and is green only when every result matches. Mac Catalyst was run locally. Windows was not run.

Versions: .NET SDK 11.0.100, workload set 11.0.100.1, Microsoft.Maui.Controls 11.0.20. iOS 27.2 simulator, Android API 36 emulator, macOS 27.2.
