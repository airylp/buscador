//! Abrir archivos desde Finder («Abrir con…», arrastrar al ícono del Dock).
//!
//! macOS entrega esos archivos llamando a `application:openURLs:` del delegado
//! de la app, pero el delegado de winit no lo implementa y entonces macOS dice
//! que «buscador no puede abrir archivos de este tipo». Aquí se añade ese método
//! en tiempo de ejecución a `NSObject` (de quien hereda el delegado de winit,
//! que aún no existe al arrancar) antes de que empiece el bucle de la app, así
//! llegan también los archivos con los que se lanza. Las rutas se dejan en una
//! cola que la app vacía en cada fotograma (`take`).
//!
//! Además, `empaquetar-mac.sh` declara en Info.plist que la app abre cualquier
//! archivo (`public.data`, rango «Alternate»: no se vuelve la predeterminada).
//!
//! Clic derecho en una carpeta: Finder no ofrece «Abrir con» para carpetas, así
//! que Info.plist declara un Servicio (`NSServices`, mensaje `mapaDeDisco`) que
//! sale en «Acciones rápidas»/«Servicios». AppKit llama a
//! `mapaDeDisco:userData:error:` del proveedor (`set_context` lo registra) con las
//! carpetas en el portapapeles del servicio; van a la misma cola y `App::open`
//! abre el mapa de disco con ellas.

use objc2::runtime::{AnyClass, AnyObject, Imp, Sel};
use objc2::sel;
use objc2_foundation::{NSArray, NSURL};
use std::path::PathBuf;
use std::sync::{Mutex, OnceLock};

static PENDING: Mutex<Vec<PathBuf>> = Mutex::new(Vec::new());
static CTX: OnceLock<eframe::egui::Context> = OnceLock::new();

/// Instala el método. Llamar en `main`, antes de `eframe::run_native`.
pub fn install() {
    // Sin la «barra de pestañas» que macOS añade sola al menú Ver (ventanas
    // agrupadas como pestañas): cada ventana de buscador es otro proceso.
    if let Some(win) = AnyClass::get(c"NSWindow") {
        // SAFETY: método de clase de NSWindow que recibe un BOOL.
        unsafe {
            let _: () = objc2::msg_send![win, setAllowsAutomaticWindowTabbing: objc2::runtime::Bool::NO];
        }
    }
    let Some(cls) = AnyClass::get(c"NSObject") else { return };
    let imp: unsafe extern "C-unwind" fn(*mut AnyObject, Sel, *mut AnyObject, *mut NSArray<NSURL>) = open_urls;
    // SAFETY: la firma coincide con la codificación «v@:@@» (void, self, _cmd, id, id).
    unsafe {
        objc2::ffi::class_addMethod(
            cls as *const AnyClass as *mut AnyClass,
            sel!(application:openURLs:),
            std::mem::transmute::<_, Imp>(imp),
            c"v@:@@".as_ptr(),
        );
    }
}

/// Para despertar la app cuando llegan archivos con la ventana en reposo.
/// También registra el proveedor del Servicio «Mapa de disco con buscador»
/// (aquí NSApp ya es el de winit; crearlo antes en `install` lo estropearía).
pub fn set_context(ctx: &eframe::egui::Context) {
    let _ = CTX.set(ctx.clone());
    use objc2::{class, msg_send};
    let Some(cls) = AnyClass::get(c"NSObject") else { return };
    let imp: unsafe extern "C-unwind" fn(*mut AnyObject, Sel, *mut AnyObject, *mut AnyObject, *mut *mut AnyObject) = service;
    // SAFETY: firma «v@:@@^@» (void, self, _cmd, NSPasteboard, NSString, NSString**);
    // el proveedor es un NSObject que se deja vivo para siempre (AppKit no lo retiene).
    unsafe {
        objc2::ffi::class_addMethod(
            cls as *const AnyClass as *mut AnyClass,
            sel!(mapaDeDisco:userData:error:),
            std::mem::transmute::<_, Imp>(imp),
            c"v@:@@^@".as_ptr(),
        );
        let app: *mut AnyObject = msg_send![class!(NSApplication), sharedApplication];
        let provider: *mut AnyObject = msg_send![class!(NSObject), new];
        if !app.is_null() && !provider.is_null() {
            let _: () = msg_send![app, setServicesProvider: provider];
        }
        unsafe extern "C" {
            fn NSUpdateDynamicServices();
        }
        NSUpdateDynamicServices();
    }
}

unsafe extern "C-unwind" fn service(_this: *mut AnyObject, _cmd: Sel, pboard: *mut AnyObject, _data: *mut AnyObject, _err: *mut *mut AnyObject) {
    let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        use objc2::{class, msg_send};
        if pboard.is_null() {
            return;
        }
        // SAFETY: NSPasteboard válido durante la llamada; se piden objetos NSURL.
        let urls: *mut NSArray<NSURL> = unsafe {
            let classes: *mut AnyObject = msg_send![class!(NSArray), arrayWithObject: class!(NSURL) as *const AnyClass as *const AnyObject];
            msg_send![pboard, readObjectsForClasses: classes, options: std::ptr::null::<AnyObject>()]
        };
        let Some(urls) = (unsafe { urls.as_ref() }) else { return };
        let got: Vec<PathBuf> = urls.iter().filter_map(|u| u.to_file_path()).collect();
        if got.is_empty() {
            return;
        }
        PENDING.lock().unwrap_or_else(|e| e.into_inner()).extend(got);
        if let Some(c) = CTX.get() {
            c.request_repaint();
        }
    }));
}

/// Archivos recibidos desde la última llamada.
pub fn take() -> Vec<PathBuf> {
    std::mem::take(&mut *PENDING.lock().unwrap_or_else(|e| e.into_inner()))
}

unsafe extern "C-unwind" fn open_urls(_this: *mut AnyObject, _cmd: Sel, _app: *mut AnyObject, urls: *mut NSArray<NSURL>) {
    // Un pánico aquí abortaría la app (viene de Objective-C).
    let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        // SAFETY: AppKit pasa un NSArray<NSURL> válido durante la llamada.
        let Some(urls) = (unsafe { urls.as_ref() }) else { return };
        let mut got = Vec::new();
        for u in urls.iter() {
            if let Some(p) = u.to_file_path() {
                got.push(p);
            }
        }
        if got.is_empty() {
            return;
        }
        PENDING.lock().unwrap_or_else(|e| e.into_inner()).extend(got);
        if let Some(c) = CTX.get() {
            c.request_repaint();
        }
    }));
}

/// Posición del ratón dentro de la ventana (en puntos de egui). Mientras se
/// arrastran archivos desde Finder, winit no informa del puntero; se le
/// pregunta directamente a macOS para saber dónde se soltaron.
pub fn mouse_in_window(ctx: &eframe::egui::Context) -> Option<eframe::egui::Pos2> {
    use objc2::{class, msg_send};
    use objc2_foundation::{NSPoint, NSRect};
    let inner = ctx.input(|i| i.viewport().inner_rect)?;
    // SAFETY: mensajes de clase de AppKit sin efectos; se comprueba el nulo.
    unsafe {
        let p: NSPoint = msg_send![class!(NSEvent), mouseLocation];
        let screens: *mut AnyObject = msg_send![class!(NSScreen), screens];
        if screens.is_null() {
            return None;
        }
        let first: *mut AnyObject = msg_send![screens, firstObject];
        if first.is_null() {
            return None;
        }
        let f: NSRect = msg_send![first, frame];
        // Cocoa cuenta la «y» desde abajo de la pantalla principal; winit/egui desde arriba.
        let (x, y) = (p.x as f32, (f.size.height - p.y) as f32);
        Some(eframe::egui::pos2(x - inner.min.x, y - inner.min.y))
    }
}
