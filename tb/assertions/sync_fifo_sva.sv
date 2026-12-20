`timescale 1ns / 1ps

module sync_fifo_sva #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH = 16,
    localparam int LEVEL_WIDTH = $clog2(DEPTH + 1)
) (
    input logic                   clk,
    input logic                   rst_n,
    input logic                   wr_en,
    input logic [DATA_WIDTH-1:0]  wr_data,
    input logic                   rd_en,
    input logic [DATA_WIDTH-1:0]  rd_data,
    input logic                   rd_valid,
    input logic                   full,
    input logic                   empty,
    input logic [LEVEL_WIDTH-1:0] level
);

  // Acceptance is evaluated from the FIFO state sampled before the active
  // edge, matching the DUT's combinational acceptance equations.
  logic wr_accept;
  logic rd_accept;

  assign rd_accept = rd_en && !empty;
  assign wr_accept = wr_en && (!full || rd_accept);

  default clocking cb @(posedge clk);
  endclocking
  default disable iff (!rst_n);

  // ------------------------------------------------------------------------
  // Safety assertions
  // ------------------------------------------------------------------------

  ap_full_empty_exclusive:
    assert property (!(full && empty))
      else $error("FIFO asserted FULL and EMPTY simultaneously");

  ap_level_in_range:
    assert property (level <= LEVEL_WIDTH'(DEPTH))
      else $error("FIFO occupancy exceeded DEPTH");

  ap_empty_level_consistent:
    assert property (empty == (level == 0))
      else $error("EMPTY flag inconsistent with occupancy");

  ap_full_level_consistent:
    assert property (full == (level == LEVEL_WIDTH'(DEPTH)))
      else $error("FULL flag inconsistent with occupancy");

  // A read requested while empty must not produce a valid read response.
  ap_underflow_blocked:
    assert property ((empty && rd_en) |=> !rd_valid)
      else $error("Read was accepted while FIFO was empty");

  // A write requested while full without a simultaneous accepted read must
  // leave occupancy and FULL status unchanged.
  ap_overflow_blocked:
    assert property ((full && wr_en && !rd_en) |=>
                     (full && level == LEVEL_WIDTH'(DEPTH)))
      else $error("Write while FULL changed FIFO occupancy");

  ap_accepted_write_data_known:
    assert property (wr_accept |-> !$isunknown(wr_data))
      else $error("Accepted write data contains X/Z");

  ap_valid_read_data_known:
    assert property (rd_valid |-> !$isunknown(rd_data))
      else $error("Valid read data contains X/Z");

  // rd_valid is registered by the DUT and must reflect the previous cycle's
  // accepted read request.
  ap_read_valid_latency:
    assert property (1'b1 |=> (rd_valid == $past(rd_accept)))
      else $error("rd_valid does not match the previous accepted read");

  // Check the externally visible occupancy transition. This is independent
  // of the DUT's internal pointers and also checks pointer wraparound effects.
  ap_level_tracks_acceptance:
    assert property (1'b1 |=>
      int'(level) == (int'($past(level)) + int'($past(wr_accept)) -
                      int'($past(rd_accept))))
      else $error("FIFO occupancy does not match accepted operations");

  // ------------------------------------------------------------------------
  // Assertion-based functional coverage (pre-edge request/state sampling)
  // ------------------------------------------------------------------------

  cp_full_simultaneous_read_write:
    cover property (full && wr_en && rd_en);

  cp_empty_simultaneous_read_write:
    cover property (empty && wr_en && rd_en);

  cp_partial_simultaneous_read_write:
    cover property (!full && !empty && wr_en && rd_en);

  cp_consecutive_depth_writes:
    cover property (wr_accept[*DEPTH]);

  cp_consecutive_depth_reads:
    cover property (rd_accept[*DEPTH]);

  cp_overflow_attempt:
    cover property (full && wr_en && !rd_en);

  cp_underflow_attempt:
    cover property (empty && rd_en);

  cp_normal_write:
    cover property (wr_accept && !rd_en);

  cp_normal_read:
    cover property (rd_accept && !wr_en);

  // Explicitly override the module-level disable iff so reset can be covered.
  cp_reset_asserted:
    cover property (@(posedge clk) disable iff (1'b0) !rst_n);

  cp_reset_release:
    cover property (@(posedge clk) disable iff (1'b0) (!rst_n ##1 rst_n));

endmodule