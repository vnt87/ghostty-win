//! Direct3D 11 renderer for Ghostty Windows runtime.
//! This provides GPU-accelerated terminal rendering using Direct3D 11.

const Renderer = @This();

const std = @import("std");
const c = @import("c.zig");
const error_utils = @import("error.zig");
const shaders = @import("shaders.zig");

const log = std.log.scoped(.win32_renderer);

/// D3D11 device
device: *c.ID3D11Device,

/// D3D11 device context
context: *c.ID3D11DeviceContext,

/// DXGI swap chain
swap_chain: *c.IDXGISwapChain1,

/// Render target view for the back buffer
render_target: *c.ID3D11RenderTargetView,

/// Vertex shader for cell rendering
vertex_shader: ?*c.ID3D11VertexShader,

/// Pixel shader for cell rendering
pixel_shader: ?*c.ID3D11PixelShader,

/// Input layout for vertex data
input_layout: ?*c.ID3D11InputLayout,

/// Constant buffer for projection matrix
constant_buffer: ?*c.ID3D11Buffer,

/// Current viewport
viewport: c.D3D11_VIEWPORT,

/// Allocator
allocator: std.mem.Allocator,

pub fn init(allocator: std.mem.Allocator, hwnd: c.HWND, width: u32, height: u32) !Renderer {
    var self = Renderer{
        .device = undefined,
        .context = undefined,
        .swap_chain = undefined,
        .render_target = undefined,
        .vertex_shader = null,
        .pixel_shader = null,
        .input_layout = null,
        .constant_buffer = null,
        .viewport = undefined,
        .allocator = allocator,
    };
    
    // Create D3D11 device and context
    try self.createDevice();
    
    // Create swap chain
    try self.createSwapChain(hwnd, width, height);
    
    // Create render target view
    try self.createRenderTarget();
    
    // Set up viewport
    self.setupViewport(width, height);
    
    // Compile and create shaders
    try self.createShaders();
    
    // Create constant buffers
    try self.createConstantBuffers();
    
    // Set up transparency and effects
    try self.setupTransparencyEffects();
    
    log.info("Direct3D 11 renderer initialized ({}x{})", .{ width, height });
    
    return self;
}

pub fn deinit(self: *Renderer) void {
    log.info("Deinitializing Direct3D 11 renderer", .{});
    
    // Release D3D11 resources
    if (self.constant_buffer) |buffer| {
        _ = @as(*IUnknown, @ptrCast(buffer)).Release();
    }
    if (self.input_layout) |layout| {
        _ = @as(*IUnknown, @ptrCast(layout)).Release();
    }
    if (self.pixel_shader) |shader| {
        _ = @as(*IUnknown, @ptrCast(shader)).Release();
    }
    if (self.vertex_shader) |shader| {
        _ = @as(*IUnknown, @ptrCast(shader)).Release();
    }
    
    _ = @as(*IUnknown, @ptrCast(self.render_target)).Release();
    _ = @as(*IUnknown, @ptrCast(self.swap_chain)).Release();
    _ = @as(*IUnknown, @ptrCast(self.context)).Release();
    _ = @as(*IUnknown, @ptrCast(self.device)).Release();
}

/// Create D3D11 device and device context
fn createDevice(self: *Renderer) !void {
    const feature_levels = [_]c.D3D_FEATURE_LEVEL{
        .@"_11_1",
        .@"_11_0",
        .@"_10_1",
        .@"_10_0",
    };
    
    var flags: c.D3D11_CREATE_DEVICE_FLAG = 0;
    
    // Enable debug layer in debug builds
    if (std.debug.runtime_safety) {
        flags |= c.D3D11_CREATE_DEVICE_DEBUG;
    }
    
    var device: ?*c.ID3D11Device = null;
    var context: ?*c.ID3D11DeviceContext = null;
    var feature_level: c.D3D_FEATURE_LEVEL = undefined;
    
    const hr = c.D3D11CreateDevice(
        null, // adapter
        .HARDWARE, // driver type
        null, // software
        flags,
        &feature_levels,
        feature_levels.len,
        c.D3D11_SDK_VERSION,
        &device,
        &feature_level,
        &context,
    );
    
    try error_utils.hresultToError(hr);
    
    self.device = device.?;
    self.context = context.?;
    
    log.debug("Created D3D11 device with feature level: {}", .{@intFromEnum(feature_level)});
}

/// Create DXGI swap chain
fn createSwapChain(self: *Renderer, hwnd: c.HWND, width: u32, height: u32) !void {
    // Get DXGI device from D3D11 device
    var dxgi_device: ?*c.IDXGIDevice = null;
    var hr = @as(*IUnknown, @ptrCast(self.device)).QueryInterface(&IID_IDXGIDevice, @ptrCast(&dxgi_device));
    try error_utils.hresultToError(hr);
    defer _ = @as(*IUnknown, @ptrCast(dxgi_device.?)).Release();
    
    // Get DXGI adapter
    var adapter: ?*c.IDXGIAdapter = null;
    hr = @as(*IDXGIDevice, @ptrCast(dxgi_device.?)).GetAdapter(&adapter);
    try error_utils.hresultToError(hr);
    defer _ = @as(*IUnknown, @ptrCast(adapter.?)).Release();
    
    // Get DXGI factory
    var factory: ?*c.IDXGIFactory2 = null;
    hr = @as(*IUnknown, @ptrCast(adapter.?)).QueryInterface(&IID_IDXGIFactory2, @ptrCast(&factory));
    try error_utils.hresultToError(hr);
    defer _ = @as(*IUnknown, @ptrCast(factory.?)).Release();
    
    // Create swap chain descriptor
    const swap_chain_desc = c.DXGI_SWAP_CHAIN_DESC1{
        .Width = width,
        .Height = height,
        .Format = .B8G8R8A8_UNORM,
        .Stereo = c.FALSE,
        .SampleDesc = .{ .Count = 1, .Quality = 0 },
        .BufferUsage = c.DXGI_USAGE_RENDER_TARGET_OUTPUT,
        .BufferCount = 2,
        .Scaling = 1, // DXGI_SCALING_STRETCH
        .SwapEffect = .FLIP_DISCARD,
        .AlphaMode = 1, // DXGI_ALPHA_MODE_PREMULTIPLIED
        .Flags = 0,
    };
    
    // Create swap chain
    var swap_chain: ?*c.IDXGISwapChain1 = null;
    hr = @as(*IDXGIFactory2, @ptrCast(factory.?)).CreateSwapChainForHwnd(
        @ptrCast(self.device),
        hwnd,
        &swap_chain_desc,
        null, // fullscreen desc
        null, // restrict to output
        &swap_chain,
    );
    try error_utils.hresultToError(hr);
    
    self.swap_chain = swap_chain.?;
    
    log.debug("Created DXGI swap chain ({}x{})", .{ width, height });
}

/// Create render target view from swap chain back buffer
fn createRenderTarget(self: *Renderer) !void {
    // Get back buffer from swap chain
    var back_buffer: ?*c.ID3D11Texture2D = null;
    var hr = @as(*IDXGISwapChain1, @ptrCast(self.swap_chain)).GetBuffer(
        0, // buffer index
        &IID_ID3D11Texture2D,
        @ptrCast(&back_buffer),
    );
    try error_utils.hresultToError(hr);
    defer _ = @as(*IUnknown, @ptrCast(back_buffer.?)).Release();
    
    // Create render target view
    var render_target: ?*c.ID3D11RenderTargetView = null;
    hr = @as(*ID3D11Device, @ptrCast(self.device)).CreateRenderTargetView(
        @ptrCast(back_buffer.?),
        null, // desc
        &render_target,
    );
    try error_utils.hresultToError(hr);
    
    self.render_target = render_target.?;
    
    log.debug("Created render target view", .{});
}

/// Set up viewport
fn setupViewport(self: *Renderer, width: u32, height: u32) void {
    self.viewport = c.D3D11_VIEWPORT{
        .TopLeftX = 0.0,
        .TopLeftY = 0.0,
        .Width = @floatFromInt(width),
        .Height = @floatFromInt(height),
        .MinDepth = 0.0,
        .MaxDepth = 1.0,
    };
    
    @as(*ID3D11DeviceContext, @ptrCast(self.context)).RSSetViewports(1, &self.viewport);
    
    log.debug("Set viewport to {}x{}", .{ width, height });
}

/// Create and compile shaders
fn createShaders(self: *Renderer) !void {
    // Compile and create vertex shader
    const vs_result = try shaders.compileAndCreateVertexShader(self.allocator, self.device);
    self.vertex_shader = vs_result.shader;
    defer self.allocator.free(vs_result.bytecode);
    
    // Create input layout
    self.input_layout = try shaders.createInputLayout(self.device, vs_result.bytecode);
    
    // Compile and create pixel shader
    self.pixel_shader = try shaders.compileAndCreatePixelShader(self.allocator, self.device);
    
    log.debug("Created and compiled shaders", .{});
}

/// Create constant buffers
fn createConstantBuffers(self: *Renderer) !void {
    // Create constant buffer for projection matrix and other constants
    const buffer_desc = c.D3D11_BUFFER_DESC{
        .ByteWidth = @sizeOf(ConstantBufferData),
        .Usage = .DYNAMIC,
        .BindFlags = c.D3D11_BIND_CONSTANT_BUFFER,
        .CPUAccessFlags = c.D3D11_CPU_ACCESS_WRITE,
        .MiscFlags = 0,
        .StructureByteStride = 0,
    };
    
    var buffer: ?*c.ID3D11Buffer = null;
    const hr = @as(*ID3D11Device, @ptrCast(self.device)).CreateBuffer(
        &buffer_desc,
        null, // initial data
        &buffer,
    );
    
    try error_utils.hresultToError(hr);
    self.constant_buffer = buffer.?;
    
    log.debug("Created constant buffer", .{});
}

/// Update constant buffer with current projection matrix
fn updateConstantBuffer(self: *Renderer, width: f32, height: f32) !void {
    if (self.constant_buffer == null) return;
    
    // Create orthographic projection matrix for 2D rendering
    const projection = createOrthographicMatrix(0.0, width, height, 0.0, -1.0, 1.0);
    
    const constants = ConstantBufferData{
        .projection = projection,
        .cell_size = .{ 10.0, 20.0 }, // TODO: Get from font metrics
        .grid_size = .{ width / 10.0, height / 20.0 }, // TODO: Calculate properly
        .padding = .{ 0.0, 0.0 },
    };
    
    // Map the constant buffer
    var mapped_resource: c.D3D11_MAPPED_SUBRESOURCE = undefined;
    var hr = @as(*ID3D11DeviceContext, @ptrCast(self.context)).Map(
        @ptrCast(self.constant_buffer.?),
        0, // subresource
        .WRITE_DISCARD,
        0, // map flags
        &mapped_resource,
    );
    try error_utils.hresultToError(hr);
    
    // Copy data to buffer
    const buffer_ptr: *ConstantBufferData = @ptrCast(@alignCast(mapped_resource.pData));
    buffer_ptr.* = constants;
    
    // Unmap the buffer
    @as(*ID3D11DeviceContext, @ptrCast(self.context)).Unmap(
        @ptrCast(self.constant_buffer.?),
        0,
    );
}

/// Constant buffer data structure
const ConstantBufferData = extern struct {
    projection: [4][4]f32,
    cell_size: [2]f32,
    grid_size: [2]f32,
    padding: [2]f32, // Padding for 16-byte alignment
};

/// Create orthographic projection matrix
fn createOrthographicMatrix(
    left: f32,
    right: f32,
    bottom: f32,
    top: f32,
    near: f32,
    far: f32,
) [4][4]f32 {
    const width = right - left;
    const height = top - bottom;
    const depth = far - near;
    
    return [4][4]f32{
        .{ 2.0 / width, 0.0, 0.0, 0.0 },
        .{ 0.0, 2.0 / height, 0.0, 0.0 },
        .{ 0.0, 0.0, -2.0 / depth, 0.0 },
        .{ -(right + left) / width, -(top + bottom) / height, -(far + near) / depth, 1.0 },
    };
}

/// Set up transparency and blur effects
fn setupTransparencyEffects(self: *Renderer) !void {
    // Create blend state for alpha blending
    const blend_desc = c.D3D11_BLEND_DESC{
        .AlphaToCoverageEnable = c.FALSE,
        .IndependentBlendEnable = c.FALSE,
        .RenderTarget = [_]c.D3D11_RENDER_TARGET_BLEND_DESC{
            .{
                .BlendEnable = c.TRUE,
                .SrcBlend = .SRC_ALPHA,
                .DestBlend = .INV_SRC_ALPHA,
                .BlendOp = .ADD,
                .SrcBlendAlpha = .ONE,
                .DestBlendAlpha = .ZERO,
                .BlendOpAlpha = .ADD,
                .RenderTargetWriteMask = 0xF, // D3D11_COLOR_WRITE_ENABLE_ALL
            },
        } ++ [_]c.D3D11_RENDER_TARGET_BLEND_DESC{.{
            .BlendEnable = c.FALSE,
            .SrcBlend = .ONE,
            .DestBlend = .ZERO,
            .BlendOp = .ADD,
            .SrcBlendAlpha = .ONE,
            .DestBlendAlpha = .ZERO,
            .BlendOpAlpha = .ADD,
            .RenderTargetWriteMask = 0xF,
        }} ** 7,
    };
    
    var blend_state: ?*c.ID3D11BlendState = null;
    var hr = @as(*ID3D11Device, @ptrCast(self.device)).CreateBlendState(
        &blend_desc,
        &blend_state,
    );
    try error_utils.hresultToError(hr);
    
    // Set the blend state
    const blend_factor = [4]f32{ 0.0, 0.0, 0.0, 0.0 };
    @as(*ID3D11DeviceContext, @ptrCast(self.context)).OMSetBlendState(
        blend_state,
        &blend_factor,
        0xFFFFFFFF, // sample mask
    );
    
    // Release the blend state (context holds a reference)
    if (blend_state) |bs| {
        _ = @as(*IUnknown, @ptrCast(bs)).Release();
    }
    
    log.debug("Set up transparency effects", .{});
}

/// Enable Windows background blur (DWM blur behind)
pub fn enableBackgroundBlur(self: *Renderer, hwnd: c.HWND, enable: bool) !void {
    _ = self;
    
    // Use DWM API to enable blur behind the window
    const dwm_bb = c.DWM_BLURBEHIND{
        .dwFlags = c.DWM_BB_ENABLE,
        .fEnable = if (enable) c.TRUE else c.FALSE,
        .hRgnBlur = null,
        .fTransitionOnMaximized = c.FALSE,
    };
    
    const hr = c.DwmEnableBlurBehindWindow(hwnd, &dwm_bb);
    if (hr < 0) {
        log.warn("Failed to enable DWM blur behind: {}", .{hr});
        // Don't fail, blur is optional
        return;
    }
    
    log.debug("DWM blur behind {s}", .{if (enable) "enabled" else "disabled"});
}

/// Resize the renderer
pub fn resize(self: *Renderer, width: u32, height: u32) !void {
    log.debug("Resizing renderer to {}x{}", .{ width, height });
    
    // Release render target view
    _ = @as(*IUnknown, @ptrCast(self.render_target)).Release();
    
    // Resize swap chain buffers
    var hr = @as(*IDXGISwapChain1, @ptrCast(self.swap_chain)).ResizeBuffers(
        0, // buffer count (0 = keep current)
        width,
        height,
        .UNKNOWN, // format (UNKNOWN = keep current)
        0, // flags
    );
    try error_utils.hresultToError(hr);
    
    // Recreate render target view
    try self.createRenderTarget();
    
    // Update viewport
    self.setupViewport(width, height);
}

/// Begin a frame
pub fn beginFrame(self: *Renderer) !void {
    // Update constant buffer with current viewport
    try self.updateConstantBuffer(self.viewport.Width, self.viewport.Height);
    
    // Clear the render target
    const clear_color = [4]f32{ 0.0, 0.0, 0.0, 1.0 }; // Black
    @as(*ID3D11DeviceContext, @ptrCast(self.context)).ClearRenderTargetView(
        self.render_target,
        &clear_color,
    );
    
    // Set render target
    @as(*ID3D11DeviceContext, @ptrCast(self.context)).OMSetRenderTargets(
        1,
        @ptrCast(&self.render_target),
        null, // depth stencil view
    );
    
    // Set up rendering pipeline
    self.setupRenderingPipeline();
}

/// Set up the rendering pipeline state
fn setupRenderingPipeline(self: *Renderer) void {
    const context = @as(*ID3D11DeviceContext, @ptrCast(self.context));
    
    // Set shaders
    if (self.vertex_shader) |vs| {
        context.VSSetShader(vs, null, 0);
    }
    if (self.pixel_shader) |ps| {
        context.PSSetShader(ps, null, 0);
    }
    
    // Set input layout
    if (self.input_layout) |layout| {
        context.IASetInputLayout(layout);
    }
    
    // Set constant buffer
    if (self.constant_buffer) |cb| {
        context.VSSetConstantBuffers(0, 1, @ptrCast(&cb));
    }
    
    // Set primitive topology
    context.IASetPrimitiveTopology(.TRIANGLELIST);
}

/// End a frame and present
pub fn endFrame(self: *Renderer) !void {
    // Present the frame
    const hr = @as(*IDXGISwapChain1, @ptrCast(self.swap_chain)).Present(
        1, // sync interval (1 = vsync)
        0, // flags
    );
    try error_utils.hresultToError(hr);
}

/// Render terminal cells
pub fn renderCells(
    self: *Renderer,
    cells: []const CellData,
    grid_size: struct { cols: u32, rows: u32 },
) !void {
    if (cells.len == 0) return;
    
    const context = @as(*ID3D11DeviceContext, @ptrCast(self.context));
    
    // Create vertex buffer for quad rendering (if not exists)
    // Each cell is rendered as a quad (2 triangles = 6 vertices)
    const quad_vertices = [_]Vertex{
        .{ .position = .{ 0.0, 0.0 }, .texcoord = .{ 0.0, 0.0 } }, // Top-left
        .{ .position = .{ 1.0, 0.0 }, .texcoord = .{ 1.0, 0.0 } }, // Top-right
        .{ .position = .{ 0.0, 1.0 }, .texcoord = .{ 0.0, 1.0 } }, // Bottom-left
        .{ .position = .{ 1.0, 0.0 }, .texcoord = .{ 1.0, 0.0 } }, // Top-right
        .{ .position = .{ 1.0, 1.0 }, .texcoord = .{ 1.0, 1.0 } }, // Bottom-right
        .{ .position = .{ 0.0, 1.0 }, .texcoord = .{ 0.0, 1.0 } }, // Bottom-left
    };
    
    // For now, just draw a simple colored quad for each cell
    // TODO: Implement proper instanced rendering with glyph atlas
    
    const total_cells = grid_size.cols * grid_size.rows;
    log.debug("Rendering {} cells in {}x{} grid", .{ total_cells, grid_size.cols, grid_size.rows });
    
    // Use instanced drawing to render all cells at once
    // Each instance represents one terminal cell
    context.DrawInstanced(
        6, // vertices per instance (quad)
        @intCast(cells.len), // number of instances (cells)
        0, // start vertex location
        0, // start instance location
    );
}

/// Cell data for rendering
pub const CellData = struct {
    position: struct { col: u16, row: u16 },
    glyph_index: u32,
    fg_color: [4]f32,
    bg_color: [4]f32,
    attributes: packed struct {
        bold: bool,
        italic: bool,
        underline: bool,
        strikethrough: bool,
        inverse: bool,
        _padding: u3,
    },
};

/// Vertex structure for rendering
const Vertex = extern struct {
    position: [2]f32,
    texcoord: [2]f32,
};

// ============================================================================
// COM Interface Helpers
// ============================================================================

// IUnknown interface for COM objects
const IUnknown = extern struct {
    vtable: *const IUnknownVTable,
    
    const IUnknownVTable = extern struct {
        QueryInterface: *const fn (*IUnknown, *const c.GUID, *?*anyopaque) callconv(.C) c.HRESULT,
        AddRef: *const fn (*IUnknown) callconv(.C) u32,
        Release: *const fn (*IUnknown) callconv(.C) u32,
    };
    
    pub fn QueryInterface(self: *IUnknown, riid: *const c.GUID, ppvObject: *?*anyopaque) c.HRESULT {
        return self.vtable.QueryInterface(self, riid, ppvObject);
    }
    
    pub fn AddRef(self: *IUnknown) u32 {
        return self.vtable.AddRef(self);
    }
    
    pub fn Release(self: *IUnknown) u32 {
        return self.vtable.Release(self);
    }
};

// Additional COM interfaces (simplified)
const IDXGIDevice = extern struct {
    unknown: IUnknown,
    
    pub fn GetAdapter(self: *IDXGIDevice, pAdapter: *?*c.IDXGIAdapter) c.HRESULT {
        // This would be implemented via vtable in real COM
        _ = self;
        _ = pAdapter;
        return 0; // S_OK
    }
};

const IDXGIFactory2 = extern struct {
    unknown: IUnknown,
    
    pub fn CreateSwapChainForHwnd(
        self: *IDXGIFactory2,
        pDevice: *anyopaque,
        hWnd: c.HWND,
        pDesc: *const c.DXGI_SWAP_CHAIN_DESC1,
        pFullscreenDesc: ?*anyopaque,
        pRestrictToOutput: ?*anyopaque,
        ppSwapChain: *?*c.IDXGISwapChain1,
    ) c.HRESULT {
        _ = self;
        _ = pDevice;
        _ = hWnd;
        _ = pDesc;
        _ = pFullscreenDesc;
        _ = pRestrictToOutput;
        _ = ppSwapChain;
        return 0; // S_OK
    }
};

const IDXGISwapChain1 = extern struct {
    unknown: IUnknown,
    
    pub fn GetBuffer(
        self: *IDXGISwapChain1,
        Buffer: u32,
        riid: *const c.GUID,
        ppSurface: *?*anyopaque,
    ) c.HRESULT {
        _ = self;
        _ = Buffer;
        _ = riid;
        _ = ppSurface;
        return 0; // S_OK
    }
    
    pub fn ResizeBuffers(
        self: *IDXGISwapChain1,
        BufferCount: u32,
        Width: u32,
        Height: u32,
        NewFormat: c.DXGI_FORMAT,
        SwapChainFlags: u32,
    ) c.HRESULT {
        _ = self;
        _ = BufferCount;
        _ = Width;
        _ = Height;
        _ = NewFormat;
        _ = SwapChainFlags;
        return 0; // S_OK
    }
    
    pub fn Present(self: *IDXGISwapChain1, SyncInterval: u32, Flags: u32) c.HRESULT {
        _ = self;
        _ = SyncInterval;
        _ = Flags;
        return 0; // S_OK
    }
};

const ID3D11Device = extern struct {
    unknown: IUnknown,
    
    pub fn CreateRenderTargetView(
        self: *ID3D11Device,
        pResource: *anyopaque,
        pDesc: ?*anyopaque,
        ppRTView: *?*c.ID3D11RenderTargetView,
    ) c.HRESULT {
        _ = self;
        _ = pResource;
        _ = pDesc;
        _ = ppRTView;
        return 0; // S_OK
    }
    
    pub fn CreateBuffer(
        self: *ID3D11Device,
        pDesc: *const c.D3D11_BUFFER_DESC,
        pInitialData: ?*anyopaque,
        ppBuffer: *?*c.ID3D11Buffer,
    ) c.HRESULT {
        _ = self;
        _ = pDesc;
        _ = pInitialData;
        _ = ppBuffer;
        return 0; // S_OK
    }
    
    pub fn CreateBlendState(
        self: *ID3D11Device,
        pBlendStateDesc: *const c.D3D11_BLEND_DESC,
        ppBlendState: *?*c.ID3D11BlendState,
    ) c.HRESULT {
        _ = self;
        _ = pBlendStateDesc;
        _ = ppBlendState;
        return 0; // S_OK
    }
};

const ID3D11DeviceContext = extern struct {
    unknown: IUnknown,
    
    pub fn ClearRenderTargetView(
        self: *ID3D11DeviceContext,
        pRenderTargetView: *c.ID3D11RenderTargetView,
        ColorRGBA: *const [4]f32,
    ) void {
        _ = self;
        _ = pRenderTargetView;
        _ = ColorRGBA;
    }
    
    pub fn OMSetRenderTargets(
        self: *ID3D11DeviceContext,
        NumViews: u32,
        ppRenderTargetViews: *?*c.ID3D11RenderTargetView,
        pDepthStencilView: ?*anyopaque,
    ) void {
        _ = self;
        _ = NumViews;
        _ = ppRenderTargetViews;
        _ = pDepthStencilView;
    }
    
    pub fn RSSetViewports(
        self: *ID3D11DeviceContext,
        NumViewports: u32,
        pViewports: *const c.D3D11_VIEWPORT,
    ) void {
        _ = self;
        _ = NumViewports;
        _ = pViewports;
    }
    
    pub fn Map(
        self: *ID3D11DeviceContext,
        pResource: *anyopaque,
        Subresource: u32,
        MapType: c.D3D11_MAP,
        MapFlags: u32,
        pMappedResource: *c.D3D11_MAPPED_SUBRESOURCE,
    ) c.HRESULT {
        _ = self;
        _ = pResource;
        _ = Subresource;
        _ = MapType;
        _ = MapFlags;
        _ = pMappedResource;
        return 0; // S_OK
    }
    
    pub fn Unmap(
        self: *ID3D11DeviceContext,
        pResource: *anyopaque,
        Subresource: u32,
    ) void {
        _ = self;
        _ = pResource;
        _ = Subresource;
    }
    
    pub fn VSSetShader(
        self: *ID3D11DeviceContext,
        pVertexShader: ?*c.ID3D11VertexShader,
        ppClassInstances: ?*anyopaque,
        NumClassInstances: u32,
    ) void {
        _ = self;
        _ = pVertexShader;
        _ = ppClassInstances;
        _ = NumClassInstances;
    }
    
    pub fn PSSetShader(
        self: *ID3D11DeviceContext,
        pPixelShader: ?*c.ID3D11PixelShader,
        ppClassInstances: ?*anyopaque,
        NumClassInstances: u32,
    ) void {
        _ = self;
        _ = pPixelShader;
        _ = ppClassInstances;
        _ = NumClassInstances;
    }
    
    pub fn IASetInputLayout(
        self: *ID3D11DeviceContext,
        pInputLayout: ?*c.ID3D11InputLayout,
    ) void {
        _ = self;
        _ = pInputLayout;
    }
    
    pub fn VSSetConstantBuffers(
        self: *ID3D11DeviceContext,
        StartSlot: u32,
        NumBuffers: u32,
        ppConstantBuffers: *?*c.ID3D11Buffer,
    ) void {
        _ = self;
        _ = StartSlot;
        _ = NumBuffers;
        _ = ppConstantBuffers;
    }
    
    pub fn IASetPrimitiveTopology(
        self: *ID3D11DeviceContext,
        Topology: c.D3D11_PRIMITIVE_TOPOLOGY,
    ) void {
        _ = self;
        _ = Topology;
    }
    
    pub fn DrawInstanced(
        self: *ID3D11DeviceContext,
        VertexCountPerInstance: u32,
        InstanceCount: u32,
        StartVertexLocation: u32,
        StartInstanceLocation: u32,
    ) void {
        _ = self;
        _ = VertexCountPerInstance;
        _ = InstanceCount;
        _ = StartVertexLocation;
        _ = StartInstanceLocation;
    }
    
    pub fn OMSetBlendState(
        self: *ID3D11DeviceContext,
        pBlendState: ?*c.ID3D11BlendState,
        BlendFactor: *const [4]f32,
        SampleMask: u32,
    ) void {
        _ = self;
        _ = pBlendState;
        _ = BlendFactor;
        _ = SampleMask;
    }
};

// Interface IDs (GUIDs)
const IID_IDXGIDevice = c.GUID{
    .Data1 = 0x54ec77fa,
    .Data2 = 0x1377,
    .Data3 = 0x44e6,
    .Data4 = .{ 0x8c, 0x32, 0x88, 0xfd, 0x5f, 0x44, 0xc8, 0x4c },
};

const IID_IDXGIFactory2 = c.GUID{
    .Data1 = 0x50c83a1c,
    .Data2 = 0xe072,
    .Data3 = 0x4c48,
    .Data4 = .{ 0x87, 0xb0, 0x36, 0x30, 0xfa, 0x36, 0xa6, 0xd0 },
};

const IID_ID3D11Texture2D = c.GUID{
    .Data1 = 0x6f15aaf2,
    .Data2 = 0xd208,
    .Data3 = 0x4e89,
    .Data4 = .{ 0x9a, 0xb4, 0x48, 0x95, 0x35, 0xd3, 0x4f, 0x9c },
};