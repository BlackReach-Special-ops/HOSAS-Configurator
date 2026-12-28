using System;
using System.Runtime.InteropServices;
using System.Collections.Generic;
internal static class DeviceProbe {
    [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
    private struct Instance {
        public uint Size; public Guid InstanceGuid; public Guid ProductGuid; public uint DeviceType;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=260)] public string InstanceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=260)] public string ProductName;
        public Guid FFDriver; public ushort UsagePage; public ushort Usage;
    }
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int EnumCallback(IntPtr instance, IntPtr context);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int EnumDevices(IntPtr self, uint deviceType, EnumCallback callback, IntPtr context, uint flags);
    [DllImport("dinput8.dll", CallingConvention=CallingConvention.StdCall)]
    private static extern int DirectInput8Create(IntPtr inst, uint version, ref Guid iid, out IntPtr obj, IntPtr outer);
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode)] private static extern IntPtr GetModuleHandle(string unused);
    public static int Main() {
        var iid = new Guid("BF798031-483A-4DA2-AA99-5D64ED369700"); // IDirectInput8W
        IntPtr di;
        int hr = DirectInput8Create(GetModuleHandle(null), 0x0800, ref iid, out di, IntPtr.Zero);
        if (hr < 0 || di == IntPtr.Zero) { Console.Error.WriteLine("DirectInput initialization failed: "+hr); return 1; }
        try {
            IntPtr table = Marshal.ReadIntPtr(di);
            // IUnknown slots 0..2, CreateDevice slot 3, EnumDevices slot 4.
            var enumerate = (EnumDevices)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(table,4*IntPtr.Size),typeof(EnumDevices));
            EnumCallback callback = delegate(IntPtr p, IntPtr ctx) {
                var x = (Instance)Marshal.PtrToStructure(p,typeof(Instance));
                Console.WriteLine(x.InstanceGuid.ToString("D")+"\t"+x.ProductName.Replace("\t"," ")+"\t"+x.InstanceName.Replace("\t"," "));
                return 1;
            };
            hr = enumerate(di,4,callback,IntPtr.Zero,1); // DI8DEVCLASS_GAMECTRL / ATTACHEDONLY
            GC.KeepAlive(callback);
            if(hr<0) { Console.Error.WriteLine("Device enumeration failed: "+hr); return 2; }
            return 0;
        } finally { Marshal.Release(di); }
    }
}

