"""Non-rendering controls for window_test.py --headless. Keep Tcl variables and its event loop."""
from functools import partial
from types import SimpleNamespace
import tkinter as tk


class Control:
    def __init__(self, kind, parent=None, **options):
        self.kind, self.parent, self.options = kind, parent, options
        self.children = []
        self.alive, self.manager = True, ''
        if parent:
            parent.children.append(self)

    def winfo_children(self):
        return list(self.children)

    def winfo_class(self):
        return self.kind

    def winfo_exists(self):
        return self.alive

    def destroy(self):
        if self.parent:
            self.parent.children.remove(self)
        self.alive = False
        for child in self.winfo_children():
            child.destroy()

    def cget(self, key):
        return self.options.get(key, '')

    __getitem__ = cget

    def configure(self, **options):
        self.options.update(options)

    def pack(self, **options):
        self.manager = 'pack'

    def pack_forget(self):
        self.manager = ''

    def winfo_manager(self):
        return self.manager

    def invoke(self):
        if self['state'] == 'disabled':
            return
        if self.kind == 'Radiobutton':
            self['variable'].set(self['value'])
        elif self.kind == 'Checkbutton':
            var = self['variable']
            var.set(int(not var.get()))
        self['command']()

    def get(self):
        return self['textvariable'].get() if self['textvariable'] else self['text']

    def insert(self, index, text):
        self.options['text'] = text

    def noop(self, *args, **kwargs):
        pass

    bind = pack_configure = pack_propagate = delete = noop
    create_oval = create_arc = create_text = create_rectangle = noop


class Root(Control):
    def __init__(self):
        super().__init__('Tk')
        self.tcl = tk.Tcl()
        self.pending = set()

    def after(self, delay, callback):
        def run():
            self.pending.discard(token)
            callback()
        token = self.tcl.after(delay, run)
        self.pending.add(token)

    def update(self):
        self.tcl.update()

    def destroy(self):
        for token in self.pending:
            self.tcl.after_cancel(token)
        super().destroy()

    def winfo_fpixels(self, unit):
        return 96

    def winfo_screenwidth(self):
        return 1440

    def winfo_screenheight(self):
        return 900

    title = geometry = resizable = protocol = attributes = lower = update_idletasks = Control.noop


def controls():
    ui = SimpleNamespace()
    for name in 'Frame Canvas Entry Button Label Radiobutton Checkbutton Text'.split():
        setattr(ui, name, partial(Control, name))

    def root():
        window = Root()
        ui.IntVar = partial(tk.IntVar, window.tcl)
        ui.StringVar = partial(tk.StringVar, window.tcl)
        return window

    ui.Tk = root
    return ui
