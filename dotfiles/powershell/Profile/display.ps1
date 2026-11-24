$Monitors = [ordered]@{
    left  = "PHLC219#9&3a7b6725&0&UID256"
    right = "PHLC219#9&3a7b6725&0&UID257"
    top   = "GSM7714#5&298979a6&1&UID4357"
}

$MonitorTopologySource = @"
using System;
using System.Linq;
using System.Runtime.InteropServices;

public static class MonitorTopology
{
    [StructLayout(LayoutKind.Sequential)]
    public struct Luid { public uint Low; public int High; }

    [StructLayout(LayoutKind.Sequential)]
    public struct PathInfo
    {
        public Luid SourceAdapter; public uint SourceId; public uint SourceModeIndex; public uint SourceStatus;
        public Luid TargetAdapter; public uint TargetId; public uint TargetModeIndex; public uint OutputTechnology;
        public uint Rotation; public uint Scaling; public uint RefreshNumerator; public uint RefreshDenominator;
        public uint ScanLineOrdering; public int TargetAvailable; public uint TargetStatus;
        public uint Flags;
    }

    [StructLayout(LayoutKind.Explicit, Size = 64)]
    public struct ModeInfo
    {
        [FieldOffset(0)] public uint InfoType; [FieldOffset(4)] public uint Id; [FieldOffset(8)] public Luid Adapter;
        [FieldOffset(16)] public ulong Data0; [FieldOffset(24)] public ulong Data1; [FieldOffset(32)] public ulong Data2;
        [FieldOffset(40)] public ulong Data3; [FieldOffset(48)] public ulong Data4; [FieldOffset(56)] public ulong Data5;
        [FieldOffset(28)] public int SourcePositionX; [FieldOffset(32)] public int SourcePositionY;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct TargetName
    {
        public uint Type; public uint Size; public Luid Adapter; public uint Id;
        public uint Flags; public uint OutputTechnology; public ushort ManufactureId; public ushort ProductCodeId; public uint ConnectorInstance;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string FriendlyName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DevicePath;
    }

    [DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint flags, out uint pathCount, out uint modeCount);
    [DllImport("user32.dll")] static extern int QueryDisplayConfig(uint flags, ref uint pathCount, [Out] PathInfo[] paths, ref uint modeCount, [Out] ModeInfo[] modes, IntPtr topology);
    [DllImport("user32.dll", EntryPoint = "QueryDisplayConfig")] static extern int QueryDisplayConfigDatabase(uint flags, ref uint pathCount, [Out] PathInfo[] paths, ref uint modeCount, [Out] ModeInfo[] modes, out uint topology);
    [DllImport("user32.dll")] static extern int DisplayConfigGetDeviceInfo(ref TargetName request);
    [DllImport("user32.dll")] static extern int SetDisplayConfig(uint pathCount, PathInfo[] paths, uint modeCount, ModeInfo[] modes, uint flags);

    const uint QdcOnlyActivePaths = 0x2;
    const uint QdcDatabaseCurrent = 0x4;
    const uint PathActive = 0x1;
    const uint GetTargetName = 2;
    const uint SdcUseSuppliedDisplayConfig = 0x20;
    const uint SdcApply = 0x80;
    const uint SdcAllowChanges = 0x400;

    public static int SetMonitors(string[] devicesOn, string[] devicesOff)
    {
        PathInfo[] pathsCurrent, pathsDatabase;
        ModeInfo[] modesCurrent, modesDatabase;
        int status = Query(QdcOnlyActivePaths, out pathsCurrent, out modesCurrent);
        if (status != 0) return status;
        status = Query(QdcDatabaseCurrent, out pathsDatabase, out modesDatabase);
        if (status != 0) return status;

        var devicesActive = pathsCurrent.Select(DevicePath).ToArray();
        var devicePrimary = DevicePath(pathsCurrent.Single(path =>
            modesCurrent[path.SourceModeIndex].SourcePositionX == 0 && modesCurrent[path.SourceModeIndex].SourcePositionY == 0));
        var pathsWanted = pathsDatabase.Where(path => (path.Flags & PathActive) != 0).Where(path =>
        {
            var device = DevicePath(path);
            if (device == devicePrimary) return true;
            bool wanted = devicesActive.Contains(device) || devicesOn.Any(device.Contains);
            return wanted && !devicesOff.Any(device.Contains);
        }).ToArray();

        return SetDisplayConfig((uint)pathsWanted.Length, pathsWanted, (uint)modesDatabase.Length, modesDatabase, SdcApply | SdcUseSuppliedDisplayConfig | SdcAllowChanges);
    }

    static int Query(uint flags, out PathInfo[] paths, out ModeInfo[] modes)
    {
        uint pathCount, modeCount, topology;
        GetDisplayConfigBufferSizes(flags, out pathCount, out modeCount);
        paths = new PathInfo[pathCount];
        modes = new ModeInfo[modeCount];
        int status = flags == QdcDatabaseCurrent
            ? QueryDisplayConfigDatabase(flags, ref pathCount, paths, ref modeCount, modes, out topology)
            : QueryDisplayConfig(flags, ref pathCount, paths, ref modeCount, modes, IntPtr.Zero);
        paths = paths.Take((int)pathCount).ToArray();
        modes = modes.Take((int)modeCount).ToArray();
        return status;
    }

    static string DevicePath(PathInfo path)
    {
        var name = new TargetName { Type = GetTargetName, Size = (uint)Marshal.SizeOf(typeof(TargetName)), Adapter = path.TargetAdapter, Id = path.TargetId };
        DisplayConfigGetDeviceInfo(ref name);
        return name.DevicePath;
    }
}
"@

# Turns the named monitors on or off, restoring their saved positions.
function Set-Monitor {
    param (
        [Parameter(Mandatory = $true, Position = 0)]
        [ValidateSet("On", "Off")]
        [string]$State,

        [Parameter(Mandatory = $true, Position = 1, ValueFromRemainingArguments = $true)]
        [ValidateSet("all", "left", "right", "top")]
        [string[]]$Name
    )

    if (-not ("MonitorTopology" -as [type])) {
        Add-Type -TypeDefinition $MonitorTopologySource
    }

    if ($Name -contains "all") {
        $Name = @($Monitors.Keys)
    }
    $devices = [string[]]@($Name | ForEach-Object { $Monitors[$_] })
    $status = switch ($State) {
        "On"  { [MonitorTopology]::SetMonitors($devices, [string[]]@()) }
        "Off" { [MonitorTopology]::SetMonitors([string[]]@(), $devices) }
    }
    if ($status -ne 0) {
        throw "SetDisplayConfig failed: $status"
    }
}
