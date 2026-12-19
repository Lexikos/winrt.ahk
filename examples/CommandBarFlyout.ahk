/*
  This script demonstrates showing a CommandBarFlyout (popup menu) with WinUI 3.
  In this example, only the secondary (vertically listed) items do anything.
*/
#requires AutoHotkey v2.1-alpha.40
#include ..
#include winrt.ahk
#include AppPackage.ahk
UseWindowsAppRuntime '1.8'

; This function is called when the process is ready to use XAML.
XamlAppLaunched() {
    ; CommandBarFlyout "needs" an element in a live XAML tree.
    win := WinRT('Microsoft.UI.Xaml.Window')()
    tb := WinRT('Microsoft.UI.Xaml.Controls.TextBlock')()
    
    ; This the actual popup menu.
    cbf := WinRT('Microsoft.UI.Xaml.Controls.CommandBarFlyout')()
    
    ; If there are both primary and secondary commands, this hides the expand/collapse button.
    ; If there are only secondary commands, this allows us to keep the menu open by canceling
    ; close (otherwise it would either close anyway or become invisible).
    cbf.AlwaysExpanded := true
    
    cbf.add_Closing((cbf, e) {
        ; This can't keep the menu open when the window closes, so there's no need to check
        ; whether we're trying to quit.
        e.Cancel := true
    })
    
    ; Add sample item #1, with a bitmap icon.
    btn := WinRT('Microsoft.UI.Xaml.Controls.AppBarButton')()
    btn.Label := "Hello"
    icon := WinRT('Microsoft.UI.Xaml.Controls.BitmapIcon')()
    icon.ShowAsMonochrome := false ; By default, color is stripped out.
    icon.UriSource := WinRT('Windows.Foundation.Uri')("file:///" A_ScriptDir "/sample.png")
    btn.Icon := icon
    btn.KeyboardAcceleratorTextOverride := "🔑" ; Fake accelerator (just for display).
    btn.add_Click((btn, *) {
        MsgBox "Clicked"
    })
    cbf.SecondaryCommands.Append(btn)
    
    ; Add sample item #2, with a symbol icon.
    btn := WinRT('Microsoft.UI.Xaml.Controls.AppBarButton')()
    btn.Label := "Goodbye"
    btn.Icon := WinRT('Microsoft.UI.Xaml.Controls.SymbolIcon')('Home')
    accel := WinRT('Microsoft.UI.Xaml.Input.KeyboardAccelerator')()
    accel.Key := 'Escape'
    btn.KeyboardAccelerators.Append(accel) ; Standard accelerator.
    btn.add_Click((btn, *) {
        win.Close()
        Persistent false
    })
    cbf.SecondaryCommands.Append(btn)
    
    ; Add sample buttons.
    for sym in ['Add', 'Remove', 'Accept', 'Cancel'] {
        btn := WinRT('Microsoft.UI.Xaml.Controls.AppBarButton')()
        btn.Icon := WinRT('Microsoft.UI.Xaml.Controls.SymbolIcon')(sym)
        cbf.PrimaryCommands.Append(btn)
    }
    
    ; CBF must be part of a live XAML tree, and can't be shown until that's initialized.
    ; The Loaded event is an easy way to act once the XAML tree is ready.
    tb.ContextFlyout := cbf
    tb.add_Loaded((tb, *) {
        opt := WinRT('Microsoft.UI.Xaml.Controls.Primitives.FlyoutShowOptions')()
        opt.Placement := 'BottomEdgeAlignedLeft'
        pt := WinRT('Windows.Foundation.Point')() ; {0,0}
        pt := WinRT('Windows.Foundation.PropertyValue').CreatePoint(pt) ; Point -> IReference<Point> (.NET calls it Nullable<Point>)
        opt.Position := pt
        ; cbf.XamlRoot := tb.XamlRoot ; This is an alternative to tb.ContextFlyout := cbf
        cbf.ShowAt(tb, opt)
    })
    
    presenter := win.AppWindow.Presenter
    presenter.IsAlwaysOnTop := true
    /*
    ; Hide the titlebar and FAIL to hide the border (instead, it makes the normally grey border shiny).
    presenter.SetBorderAndTitleBar(false, false)
    ; Making the window non-resizable removes a sliver of titlebar which is otherwise present.
    presenter.IsResizable := false
    ; WinUI, in its infinite wisdom, rejects these "preferred" values and won't allow the
    ; window to be smaller than approximately the minimum size of a titlebar, even though
    ; this window doesn't have one:
    presenter.PreferredMinimumWidth :=
    presenter.PreferredMinimumHeight := WinRT('Windows.Foundation.PropertyValue').CreateInt32(0)
    */
    ; All of the above fails to achieve a 0x0 window, but this works (-(WS_CAPTION|WS_SIZEBOX)):
    WinSetStyle -0xC40000, win.AppWindow.Id.Value
    ; Move and resize to {0,0,0,0}; doing this via WinMove confuses WinUI.
    win.AppWindow.MoveAndResize(WinRT('Windows.Graphics.RectInt32')())
    
    ; The taskbar button can be used to focus/hide/show the menu.
    ;win.AppWindow.IsShownInSwitchers := false
    
    ; Assign Content last so that the tb.Loaded event isn't raised too early.
    ; This way, the event is generally raised during the Activate() call.
    win.Content := tb
    win.Activate()
    
    ; This just makes the script automatically persistent until win.Close() is called:
    Gui('-Caption +Parent' win.AppWindow.Id.Value).Show('w0 h0')
}


/*
The startup process for Xaml is:
  1. Create a dispatcher queue.
  2. Create a Microsoft.UI.Xaml.Application, which Xaml can use to look up resources.
  3. Initialize Xaml hosting by calling WindowsXamlManager.InitializeForCurrentThread()
     (or by instantiating a DesktopWindowXamlSource, which calls it for us).
    a. Xaml calls our Application.OnLaunched(), which calls XamlAppLaunched.
    b. Add XamlControlsResources to our App's resources (must be done by OnLaunched).

Side note: If you instantiate a DesktopWindowXamlSource (to put XAML on a GUI) without
 first calling WindowsXamlManager.InitializeForCurrentThread(), it is called for you and
 OnLaunched is called before the constructor returns.

Application.Start(callback) is a more succinct way to take care of steps 1 and 3, but
in that case Start runs its own message loop until all XAML windows are closed, then
shuts down XAML.  It's more appropriate for a "WinUI App" than a script which is just
utilizing XAML for a secondary user interface.
*/

run_app_synchronously := false

if run_app_synchronously {
    WinRT('Microsoft.UI.Xaml.Application').Start((*) {
        CreateXamlApp()
    })
} else {
    StartXamlAppAsync()
}

StartXamlAppAsync() {
    dqc := WinRT('Microsoft.UI.Dispatching.DispatcherQueueController').CreateOnCurrentThread()
    OnExit (*) => dqc.ShutdownQueue()

    CreateXamlApp()

    ; This causes XamlAppLaunched to be called (via Application.OnLaunched).
    WinRT('Microsoft.UI.Xaml.Hosting.WindowsXamlManager').InitializeForCurrentThread()
}

CreateXamlApp() {
    global XamlApp ; This can safely be changed to static if desired.
    if IsSet(XamlApp) {
        throw Error("Application already created")
    }
    ; IUnknown interface methods:
    QueryInterface(that, riid, ppvObject) {
        guid := GuidToString(riid)
        if (guid == "{A33E81EF-C665-503B-8827-D27EF1720A06}") { ; IApplicationOverrides
            ObjAddRef(NumGet(that, A_PtrSize, "ptr"))
            NumPut("ptr", that, ppvObject)
            return 0
        }
        if (guid == "{A96251F0-2214-5D53-8746-CE99A2593CD7}") { ; IXamlMetaDataProvider
            ObjAddRef(provider.ptr)
            NumPut("ptr", provider.ptr, ppvObject)
            return 0
        }
        return ComCall(0, inner, "ptr", riid, "ptr", ppvObject, "int")
    }
    AddRef(that) {
        n := ObjAddRef(NumGet(that, A_PtrSize, "ptr"))
        return n
    }
    Release(that) {
        n := ObjRelease(NumGet(that, A_PtrSize, "ptr"))
        if n = 0 {
            XamlApp := unset
            provider := unset
            inner := unset
        }
        return n
    }
    ; IInspectable interface methods:
    GetIids(that, iidCount, iids) {
        return 0x80004001 ; E_NOTIMPL
    }
    GetRuntimeClassName(that, className) {
        NumPut("Ptr", WindowsCreateString("Microsoft.UI.Xaml.Application"), className)
        return 0
    }
    GetTrustLevel(that, trustLevel) {
        return 0x80004001 ; E_NOTIMPL
    }
    ; IApplicationOverrides interface method:
    OnLaunched(that, args) {
        ; All the rest of this process is just so that we can register these resources:
        res := WinRT('Microsoft.UI.Xaml.Controls.XamlControlsResources')()
        XamlApp.Resources.MergedDictionaries.Append(res)
        
        ; Now that the boilerplate initialization is done...
        XamlAppLaunched()
    }
    ; In the functions above,
    ;   that == obj_and_vtbl.ptr
    ;   NumGet(that, A_PtrSize, 'ptr') == ObjPtr(obj_and_vtbl)
    obj_and_vtbl := IntPtr[9]()
    NumPut(
        'ptr', obj_and_vtbl.Ptr + A_PtrSize * 2,
        'ptr', ObjPtr(obj_and_vtbl),
        ; Virtual function table:
        'ptr', CallbackCreate(QueryInterface),
        'ptr', CallbackCreate(AddRef),
        'ptr', CallbackCreate(Release),
        'ptr', CallbackCreate(GetIids),
        'ptr', CallbackCreate(GetRuntimeClassName),
        'ptr', CallbackCreate(GetTrustLevel),
        'ptr', CallbackCreate(OnLaunched),
        obj_and_vtbl)
    provider := WinRT("Microsoft.UI.Xaml.XamlTypeInfo.XamlControlsXamlMetaDataProvider")()
    XamlApp := WinRT('Microsoft.UI.Xaml.Application')(obj_and_vtbl, &inner)
    return XamlApp
}

