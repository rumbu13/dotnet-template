using __Name__;

var builder = Host.CreateApplicationBuilder(args);
builder.Services.AddHostedService<Worker>();

// Run as a Windows service or a Linux systemd service when installed as one.
builder.Services.AddWindowsService();
builder.Services.AddSystemd();

builder.Build().Run();
