// Exact combinational normalization of five unsigned six-bit costs.
// Parallel 7-bit differences. The sign bits implement all comparisons;
// first minimum wins on ties (any minimum gives identical deficits).
// No extra cycle, state or changed Bayesian probability/cost LUT.
function automatic [24:0] bayes_normalize_v74(input [29:0] z_pack);
    integer i, j;
    reg [6:0] delta [0:24];
    reg [4:0] winner;
    reg [4:0] selected;
    begin
        for (i=0; i<5; i=i+1)
            for (j=0; j<5; j=j+1)
                delta[5*i+j] = {1'b0,z_pack[6*i+:6]} -
                               {1'b0,z_pack[6*j+:6]};

        // i wins iff z_i < all lower-index values and z_i <= all higher-index values.
        for (i=0; i<5; i=i+1) begin
            winner[i] = 1'b1;
            for (j=0; j<5; j=j+1) begin
                if (j<i)
                    winner[i] = winner[i] & delta[5*i+j][6];
                else if (j>i)
                    winner[i] = winner[i] & ~delta[5*j+i][6];
            end
        end

        // Only the selected minimum can contribute. Its difference is always
        // nonnegative and fits unsigned six bits. Bit 5 implies saturation.
        for (i=0; i<5; i=i+1) begin
            selected = 5'd0;
            for (j=0; j<5; j=j+1) begin
                selected = selected |
                    ({5{winner[j]}} &
                     (delta[5*i+j][5] ? 5'd31 : delta[5*i+j][4:0]));
            end
            bayes_normalize_v74[5*i+:5] = selected;
        end
    end
endfunction
