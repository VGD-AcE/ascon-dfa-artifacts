localparam [127:0] BASE_KEY   = 128'h000102030405060708090A0B0C0D0E0F;
localparam [127:0] BASE_NONCE = 128'h101112131415161718191A1B1C1D1E1F;
localparam [255:0] BASE_PT    = 256'h202122232425262728292A2B2C2D2E2F303132333435363738393A3B3C3D3E3F;
localparam [255:0] BASE_AD    = 256'h303132333435363738393A3B3C3D3E3F404142434445464748494A4B4C4D4E4F;

localparam [255:0] EXPECTED_CT0 =
    256'hCB34D04660A66DBFBE9C856601F5B8AA51A499B55AC8F7FBEFBC331A613EE9CD;
localparam [127:0] EXPECTED_TAG0 =
    128'hFD191750A47F211C0A15ED28173D7CAA;

function automatic [127:0] mix128(input [127:0] x, input integer idx);
    reg [127:0] y;
    reg [31:0]  z;
    begin
        z = 32'h9E3779B9 ^ idx ^ (idx << 16);
        y = x ^ {z, (z ^ 32'hA5A5A5A5), (z + 32'h3C6EF372), (z ^ 32'hC2F5A5C0)};
        y = y ^ (y << 13);
        y = y ^ (y >> 7);
        y = y ^ (y << 17);
        mix128 = y;
    end
endfunction

task automatic load_vector(input integer idx);
    reg [127:0] a0, a1, p0, p1;
    begin
        if (idx == 0) begin
            key   = BASE_KEY;
            nonce = BASE_NONCE;
            ad    = BASE_AD;
            pt    = BASE_PT;
        end else begin
            key   = mix128(BASE_KEY, idx);
            nonce = mix128(BASE_NONCE, idx + 101);
            a0 = mix128(BASE_AD[255:128], idx + 211);
            a1 = mix128(BASE_AD[127:0],   idx + 307);
            p0 = mix128(BASE_PT[255:128], idx + 401);
            p1 = mix128(BASE_PT[127:0],   idx + 503);
            ad = {a0, a1};
            pt = {p0, p1};
        end
    end
endtask
