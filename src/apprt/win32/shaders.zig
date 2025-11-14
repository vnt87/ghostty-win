//! HLSL shader compilation and management for Ghostty Windows renderer.

const std = @import("std");
const c = @import("c.zig");
const error_utils = @import("error.zig");

const log = std.log.scoped(.win32_shaders);

/// Vertex shader HLSL source code
const VERTEX_SHADER_SOURCE =
    \\struct VSInput {
    \\    float2 position : POSITION;
    \\    float2 texcoord : TEXCOORD0;
    \\    uint instanceId : SV_InstanceID;
    \\};
    \\
    \\struct VSOutput {
    \\    float4 position : SV_POSITION;
    \\    float2 texcoord : TEXCOORD0;
    \\    uint instanceId : TEXCOORD1;
    \\};
    \\
    \\cbuffer Constants : register(b0) {
    \\    float4x4 projection;
    \\    float2 cellSize;
    \\    float2 gridSize;
    \\};
    \\
    \\VSOutput main(VSInput input) {
    \\    VSOutput output;
    \\    
    \\    // Calculate cell position from instance ID
    \\    uint col = input.instanceId % (uint)gridSize.x;
    \\    uint row = input.instanceId / (uint)gridSize.x;
    \\    
    \\    // Transform vertex position to cell position
    \\    float2 cellPos = float2(col, row) * cellSize;
    \\    float2 vertexPos = cellPos + input.position * cellSize;
    \\    
    \\    // Transform to clip space
    \\    output.position = mul(projection, float4(vertexPos, 0.0, 1.0));
    \\    output.texcoord = input.texcoord;
    \\    output.instanceId = input.instanceId;
    \\    
    \\    return output;
    \\}
;

/// Pixel shader HLSL source code
const PIXEL_SHADER_SOURCE =
    \\struct PSInput {
    \\    float4 position : SV_POSITION;
    \\    float2 texcoord : TEXCOORD0;
    \\    uint instanceId : TEXCOORD1;
    \\};
    \\
    \\Texture2D glyphAtlas : register(t0);
    \\SamplerState glyphSampler : register(s0);
    \\
    \\StructuredBuffer<float4> cellColors : register(t1);
    \\StructuredBuffer<uint> cellGlyphs : register(t2);
    \\
    \\float4 main(PSInput input) : SV_TARGET {
    \\    // Get cell data
    \\    uint cellIndex = input.instanceId;
    \\    float4 color = cellColors[cellIndex];
    \\    uint glyphIndex = cellGlyphs[cellIndex];
    \\    
    \\    // Sample glyph from atlas
    \\    // TODO: Calculate proper UV coordinates from glyph index
    \\    float2 atlasUV = input.texcoord; // Placeholder
    \\    float4 glyphSample = glyphAtlas.Sample(glyphSampler, atlasUV);
    \\    
    \\    // Apply color
    \\    return float4(color.rgb, color.a * glyphSample.a);
    \\}
;

/// Compile HLSL shader source to bytecode
pub fn compileShader(
    allocator: std.mem.Allocator,
    source: []const u8,
    entry_point: []const u8,
    target: []const u8,
) ![]u8 {
    // Convert strings to null-terminated for D3DCompile
    const source_z = try allocator.dupeZ(u8, source);
    defer allocator.free(source_z);
    
    const entry_point_z = try allocator.dupeZ(u8, entry_point);
    defer allocator.free(entry_point_z);
    
    const target_z = try allocator.dupeZ(u8, target);
    defer allocator.free(target_z);
    
    var blob: ?*c.ID3DBlob = null;
    var error_blob: ?*c.ID3DBlob = null;
    
    const hr = c.D3DCompile(
        source_z.ptr,
        source_z.len,
        null, // source name
        null, // defines
        null, // include
        entry_point_z.ptr,
        target_z.ptr,
        0, // flags1
        0, // flags2
        &blob,
        &error_blob,
    );
    
    defer {
        if (blob) |b| _ = @as(*IUnknown, @ptrCast(b)).Release();
        if (error_blob) |b| _ = @as(*IUnknown, @ptrCast(b)).Release();
    }
    
    if (hr < 0) {
        if (error_blob) |err_blob| {
            const error_msg = @as(*ID3DBlob, @ptrCast(err_blob)).GetBufferPointer();
            const error_size = @as(*ID3DBlob, @ptrCast(err_blob)).GetBufferSize();
            const error_str = @as([*]const u8, @ptrCast(error_msg))[0..error_size];
            log.err("Shader compilation failed: {s}", .{error_str});
        }
        try error_utils.hresultToError(hr);
    }
    
    const bytecode_ptr = @as(*ID3DBlob, @ptrCast(blob.?)).GetBufferPointer();
    const bytecode_size = @as(*ID3DBlob, @ptrCast(blob.?)).GetBufferSize();
    const bytecode_slice = @as([*]const u8, @ptrCast(bytecode_ptr))[0..bytecode_size];
    
    return try allocator.dupe(u8, bytecode_slice);
}

/// Create vertex shader from compiled bytecode
pub fn createVertexShader(
    device: *c.ID3D11Device,
    bytecode: []const u8,
) !*c.ID3D11VertexShader {
    var shader: ?*c.ID3D11VertexShader = null;
    
    const hr = @as(*ID3D11Device, @ptrCast(device)).CreateVertexShader(
        bytecode.ptr,
        bytecode.len,
        null, // class linkage
        &shader,
    );
    
    try error_utils.hresultToError(hr);
    return shader.?;
}

/// Create pixel shader from compiled bytecode
pub fn createPixelShader(
    device: *c.ID3D11Device,
    bytecode: []const u8,
) !*c.ID3D11PixelShader {
    var shader: ?*c.ID3D11PixelShader = null;
    
    const hr = @as(*ID3D11Device, @ptrCast(device)).CreatePixelShader(
        bytecode.ptr,
        bytecode.len,
        null, // class linkage
        &shader,
    );
    
    try error_utils.hresultToError(hr);
    return shader.?;
}

/// Create input layout for vertex data
pub fn createInputLayout(
    device: *c.ID3D11Device,
    vertex_bytecode: []const u8,
) !*c.ID3D11InputLayout {
    const input_elements = [_]c.D3D11_INPUT_ELEMENT_DESC{
        .{
            .SemanticName = "POSITION",
            .SemanticIndex = 0,
            .Format = .R32G32_FLOAT,
            .InputSlot = 0,
            .AlignedByteOffset = 0,
            .InputSlotClass = .PER_VERTEX_DATA,
            .InstanceDataStepRate = 0,
        },
        .{
            .SemanticName = "TEXCOORD",
            .SemanticIndex = 0,
            .Format = .R32G32_FLOAT,
            .InputSlot = 0,
            .AlignedByteOffset = 8, // 2 floats = 8 bytes
            .InputSlotClass = .PER_VERTEX_DATA,
            .InstanceDataStepRate = 0,
        },
    };
    
    var layout: ?*c.ID3D11InputLayout = null;
    
    const hr = @as(*ID3D11Device, @ptrCast(device)).CreateInputLayout(
        &input_elements,
        input_elements.len,
        vertex_bytecode.ptr,
        vertex_bytecode.len,
        &layout,
    );
    
    try error_utils.hresultToError(hr);
    return layout.?;
}

/// Compile and create vertex shader
pub fn compileAndCreateVertexShader(
    allocator: std.mem.Allocator,
    device: *c.ID3D11Device,
) !struct { shader: *c.ID3D11VertexShader, bytecode: []u8 } {
    const bytecode = try compileShader(
        allocator,
        VERTEX_SHADER_SOURCE,
        "main",
        "vs_5_0",
    );
    errdefer allocator.free(bytecode);
    
    const shader = try createVertexShader(device, bytecode);
    
    return .{ .shader = shader, .bytecode = bytecode };
}

/// Compile and create pixel shader
pub fn compileAndCreatePixelShader(
    allocator: std.mem.Allocator,
    device: *c.ID3D11Device,
) !*c.ID3D11PixelShader {
    const bytecode = try compileShader(
        allocator,
        PIXEL_SHADER_SOURCE,
        "main",
        "ps_5_0",
    );
    defer allocator.free(bytecode);
    
    return try createPixelShader(device, bytecode);
}

// ============================================================================
// COM Interface Extensions
// ============================================================================

const IUnknown = @import("Renderer.zig").IUnknown;

const ID3DBlob = extern struct {
    unknown: IUnknown,
    
    pub fn GetBufferPointer(self: *ID3DBlob) *anyopaque {
        _ = self;
        return undefined; // Would be implemented via vtable
    }
    
    pub fn GetBufferSize(self: *ID3DBlob) usize {
        _ = self;
        return 0; // Would be implemented via vtable
    }
};

const ID3D11Device = extern struct {
    unknown: IUnknown,
    
    pub fn CreateVertexShader(
        self: *ID3D11Device,
        pShaderBytecode: *const anyopaque,
        BytecodeLength: usize,
        pClassLinkage: ?*anyopaque,
        ppVertexShader: *?*c.ID3D11VertexShader,
    ) c.HRESULT {
        _ = self;
        _ = pShaderBytecode;
        _ = BytecodeLength;
        _ = pClassLinkage;
        _ = ppVertexShader;
        return 0; // S_OK
    }
    
    pub fn CreatePixelShader(
        self: *ID3D11Device,
        pShaderBytecode: *const anyopaque,
        BytecodeLength: usize,
        pClassLinkage: ?*anyopaque,
        ppPixelShader: *?*c.ID3D11PixelShader,
    ) c.HRESULT {
        _ = self;
        _ = pShaderBytecode;
        _ = BytecodeLength;
        _ = pClassLinkage;
        _ = ppPixelShader;
        return 0; // S_OK
    }
    
    pub fn CreateInputLayout(
        self: *ID3D11Device,
        pInputElementDescs: [*]const c.D3D11_INPUT_ELEMENT_DESC,
        NumElements: u32,
        pShaderBytecodeWithInputSignature: *const anyopaque,
        BytecodeLength: usize,
        ppInputLayout: *?*c.ID3D11InputLayout,
    ) c.HRESULT {
        _ = self;
        _ = pInputElementDescs;
        _ = NumElements;
        _ = pShaderBytecodeWithInputSignature;
        _ = BytecodeLength;
        _ = ppInputLayout;
        return 0; // S_OK
    }
};