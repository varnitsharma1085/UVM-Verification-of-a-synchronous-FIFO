`timescale 1ns / 1ps

package fifo_uvm_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  localparam int DATA_WIDTH = 8;
  localparam int DEPTH      = 16;

  // --------------------------------------------------------------------------
  // Transaction
  // --------------------------------------------------------------------------
  class fifo_item extends uvm_sequence_item;
    rand bit                      wr_en;
    rand bit                      rd_en;
    rand bit [DATA_WIDTH-1:0]     wr_data;

    bit       [DATA_WIDTH-1:0]     rd_data;
    bit                           rd_valid;
    bit                           full;
    bit                           empty;
    int unsigned                  level;
    bit                           wr_accepted;
    bit                           rd_accepted;

    // State immediately before the active clock edge. The monitor also
    // records full/empty/level after the DUT updates.
    bit                           pre_full;
    bit                           pre_empty;
    int unsigned                  pre_level;

    constraint c_activity {
      {wr_en, rd_en} dist {
        2'b00 := 1,
        2'b01 := 3,
        2'b10 := 3,
        2'b11 := 3
      };
    }

    `uvm_object_utils_begin(fifo_item)
      `uvm_field_int(wr_en,        UVM_DEFAULT)
      `uvm_field_int(rd_en,        UVM_DEFAULT)
      `uvm_field_int(wr_data,      UVM_HEX)
      `uvm_field_int(rd_data,      UVM_HEX)
      `uvm_field_int(rd_valid,     UVM_DEFAULT)
      `uvm_field_int(full,         UVM_DEFAULT)
      `uvm_field_int(empty,        UVM_DEFAULT)
      `uvm_field_int(level,        UVM_DEC)
      `uvm_field_int(wr_accepted,  UVM_DEFAULT)
      `uvm_field_int(rd_accepted,  UVM_DEFAULT)
      `uvm_field_int(pre_full,     UVM_DEFAULT)
      `uvm_field_int(pre_empty,    UVM_DEFAULT)
      `uvm_field_int(pre_level,    UVM_DEC)
    `uvm_object_utils_end

    function new(string name = "fifo_item");
      super.new(name);
    endfunction
  endclass

  // --------------------------------------------------------------------------
  // Sequencer and driver
  // --------------------------------------------------------------------------
  class fifo_sequencer extends uvm_sequencer #(fifo_item);
    `uvm_component_utils(fifo_sequencer)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
  endclass

  class fifo_driver extends uvm_driver #(fifo_item);
    `uvm_component_utils(fifo_driver)
    virtual fifo_if #(DATA_WIDTH, DEPTH) vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual fifo_if #(DATA_WIDTH, DEPTH))::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "fifo_if was not supplied through uvm_config_db")
    endfunction

    task run_phase(uvm_phase phase);
      vif.drv_cb.wr_en   <= 1'b0;
      vif.drv_cb.rd_en   <= 1'b0;
      vif.drv_cb.wr_data <= '0;
      wait (vif.rst_n === 1'b1);

      forever begin
        seq_item_port.get_next_item(req);
        // Clocking-block outputs are driven on the falling edge. The DUT
        // samples them on the following rising edge.
        vif.drv_cb.wr_en   <= req.wr_en;
        vif.drv_cb.rd_en   <= req.rd_en;
        vif.drv_cb.wr_data <= req.wr_data;
        @(vif.drv_cb);
        vif.drv_cb.wr_en <= 1'b0;
        vif.drv_cb.rd_en <= 1'b0;
        seq_item_port.item_done();
      end
    endtask
  endclass

  // --------------------------------------------------------------------------
  // Monitor
  // --------------------------------------------------------------------------
  class fifo_monitor extends uvm_monitor;
    `uvm_component_utils(fifo_monitor)
    virtual fifo_if #(DATA_WIDTH, DEPTH) vif;
    uvm_analysis_port #(fifo_item) ap;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual fifo_if #(DATA_WIDTH, DEPTH))::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "fifo_if was not supplied through uvm_config_db")
    endfunction

    task run_phase(uvm_phase phase);
      fifo_item tr;
      bit pre_full;
      bit pre_empty;
      bit pre_wr_en;
      bit pre_rd_en;

      wait (vif.rst_n === 1'b1);
      forever begin
        @(posedge vif.clk);

        // Capture request and pre-edge flags before the DUT's NBA updates.
        // Acceptance must be calculated from this pre-edge FIFO state.
        tr         = fifo_item::type_id::create("tr");
        pre_wr_en  = vif.wr_en;
        pre_rd_en  = vif.rd_en;
        pre_full   = vif.full;
        pre_empty  = vif.empty;
        tr.wr_en   = pre_wr_en;
        tr.rd_en   = pre_rd_en;
        tr.wr_data = vif.wr_data;
        tr.pre_full  = pre_full;
        tr.pre_empty = pre_empty;
        tr.pre_level = vif.level;
        tr.rd_accepted = pre_rd_en && !pre_empty;
        tr.wr_accepted = pre_wr_en && (!pre_full || tr.rd_accepted);

        // Wait for the DUT's nonblocking assignments. These are post-edge
        // response/status values and must be compared with the updated model.
        #1ps;
        tr.rd_data  = vif.rd_data;
        tr.rd_valid = vif.rd_valid;
        tr.full     = vif.full;
        tr.empty    = vif.empty;
        tr.level    = vif.level;
        ap.write(tr);
      end
    endtask
  endclass

  // --------------------------------------------------------------------------
  // Agent
  // --------------------------------------------------------------------------
  class fifo_agent extends uvm_agent;
    `uvm_component_utils(fifo_agent)
    fifo_sequencer sqr;
    fifo_driver    drv;
    fifo_monitor   mon;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      mon = fifo_monitor::type_id::create("mon", this);
      if (get_is_active() == UVM_ACTIVE) begin
        sqr = fifo_sequencer::type_id::create("sqr", this);
        drv = fifo_driver::type_id::create("drv", this);
      end
    endfunction

    function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);
      if (get_is_active() == UVM_ACTIVE)
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass

  // --------------------------------------------------------------------------
  // Self-checking reference-model scoreboard
  // --------------------------------------------------------------------------
  class fifo_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(fifo_scoreboard)
    uvm_analysis_imp #(fifo_item, fifo_scoreboard) analysis_export;
    bit [DATA_WIDTH-1:0] model_q[$];

    int unsigned writes;
    int unsigned reads;
    int unsigned rejected_writes;
    int unsigned rejected_reads;
    int unsigned mismatches;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      analysis_export = new("analysis_export", this);
    endfunction

    function void report_error(string id, string msg);
      mismatches++;
      `uvm_error(id, msg)
    endfunction

    function void write(fifo_item tr);
      bit [DATA_WIDTH-1:0] expected;

      // Check pre-edge occupancy before applying this cycle's operations.
      if (model_q.size() != tr.pre_level)
        report_error("PRE_LEVEL", $sformatf("Reference pre-level=%0d, DUT pre-level=%0d",
                                            model_q.size(), tr.pre_level));

      // Read first: simultaneous read/write at FULL returns the old head,
      // then appends the newly accepted write at the tail.
      if (tr.rd_accepted) begin
        if (model_q.size() == 0) begin
          report_error("MODEL_UDF", "DUT accepted a read while reference queue was empty");
        end else begin
          expected = model_q.pop_front();
          reads++;
          if (!tr.rd_valid)
            report_error("RD_VALID", "Accepted read did not assert rd_valid");
          else if (tr.rd_data !== expected)
            report_error("DATA", $sformatf("Expected 0x%0h, received 0x%0h", expected, tr.rd_data));
        end
      end else begin
        if (tr.rd_en) rejected_reads++;
        if (tr.rd_valid)
          report_error("SPURIOUS", "rd_valid asserted without an accepted read");
      end

      if (tr.wr_accepted) begin
        if (model_q.size() >= DEPTH)
          report_error("MODEL_OFL", "Reference queue overflow before accepted write");
        else begin
          model_q.push_back(tr.wr_data);
          writes++;
        end
      end else if (tr.wr_en) begin
        rejected_writes++;
      end

      // Compare post-edge state against the updated reference model.
      if (model_q.size() != tr.level)
        report_error("LEVEL", $sformatf("Reference level=%0d, DUT level=%0d",
                                        model_q.size(), tr.level));
      if (tr.level > DEPTH)
        report_error("LEVEL_RANGE", $sformatf("DUT level %0d exceeds depth %0d", tr.level, DEPTH));
      if (tr.empty !== (tr.level == 0))
        report_error("EMPTY_FLAG", "EMPTY flag does not agree with post-edge occupancy");
      if (tr.full !== (tr.level == DEPTH))
        report_error("FULL_FLAG", "FULL flag does not agree with post-edge occupancy");
    endfunction

    function void check_phase(uvm_phase phase);
      super.check_phase(phase);
      if (model_q.size() != 0)
        report_error("NOT_EMPTY", $sformatf("%0d reference entries remain after test", model_q.size()));
      if (writes == 0 || reads == 0)
        report_error("NO_TRAFFIC", "Test did not complete both writes and reads");
    endfunction

    function void report_phase(uvm_phase phase);
      super.report_phase(phase);
      `uvm_info("FIFO_SCOREBOARD", "========== SCOREBOARD REPORT ==========", UVM_NONE)
      `uvm_info("FIFO_SCOREBOARD", $sformatf("Accepted writes : %0d", writes), UVM_NONE)
      `uvm_info("FIFO_SCOREBOARD", $sformatf("Accepted reads  : %0d", reads), UVM_NONE)
      `uvm_info("FIFO_SCOREBOARD", $sformatf("Rejected writes : %0d", rejected_writes), UVM_NONE)
      `uvm_info("FIFO_SCOREBOARD", $sformatf("Rejected reads  : %0d", rejected_reads), UVM_NONE)
      `uvm_info("FIFO_SCOREBOARD", $sformatf("Mismatches      : %0d", mismatches), UVM_NONE)
      `uvm_info("FIFO_SCOREBOARD", $sformatf("Final model depth: %0d", model_q.size()), UVM_NONE)
      if (mismatches == 0 && model_q.size() == 0)
        `uvm_info("FIFO_SCOREBOARD", "SCOREBOARD PASS", UVM_NONE)
      else
        `uvm_error("FIFO_SCOREBOARD", "SCOREBOARD FAIL")
      `uvm_info("FIFO_SCOREBOARD", "======================================", UVM_NONE)
    endfunction
  endclass

  // --------------------------------------------------------------------------
  // Functional coverage. Operations/status are sampled PRE-edge so the cross
  // describes the state in which the request was actually presented.
  // Occupancy-after is sampled POST-edge to measure resulting FIFO levels.
  // --------------------------------------------------------------------------
  class fifo_coverage extends uvm_subscriber #(fifo_item);
    `uvm_component_utils(fifo_coverage)
    fifo_item sample;

    int unsigned total_samples;
    int unsigned op_count[4];
    int unsigned pre_status_count[3];
    int unsigned post_level_count[5];
    int unsigned accept_count[4];
    int unsigned op_status_count[4][3];

    covergroup fifo_cg;
      option.per_instance = 1;

      cp_operation: coverpoint {sample.wr_en, sample.rd_en} {
        bins idle = {2'b00};
        bins read = {2'b01};
        bins write = {2'b10};
        bins simultaneous = {2'b11};
      }

      cp_pre_status: coverpoint {sample.pre_full, sample.pre_empty} {
        bins empty_state = {2'b01};
        bins partial_state = {2'b00};
        bins full_state = {2'b10};
        illegal_bins impossible = {2'b11};
      }

      cp_pre_level: coverpoint sample.pre_level {
        bins empty = {0};
        bins low = {[1:DEPTH/2-1]};
        bins half = {DEPTH/2};
        bins high = {[DEPTH/2+1:DEPTH-1]};
        bins full = {DEPTH};
        illegal_bins out_of_range = {[DEPTH+1:$]};
      }

      cp_post_level: coverpoint sample.level {
        bins empty = {0};
        bins low = {[1:DEPTH/2-1]};
        bins half = {DEPTH/2};
        bins high = {[DEPTH/2+1:DEPTH-1]};
        bins full = {DEPTH};
        illegal_bins out_of_range = {[DEPTH+1:$]};
      }

      cp_acceptance: coverpoint {sample.wr_accepted, sample.rd_accepted} {
        bins neither = {2'b00};
        bins read_only = {2'b01};
        bins write_only = {2'b10};
        bins both = {2'b11};
      }

      cx_operation_pre_status: cross cp_operation, cp_pre_status;
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      fifo_cg = new();
      total_samples = 0;
      foreach (op_count[i]) op_count[i] = 0;
      foreach (pre_status_count[i]) pre_status_count[i] = 0;
      foreach (post_level_count[i]) post_level_count[i] = 0;
      foreach (accept_count[i]) accept_count[i] = 0;
      foreach (op_status_count[i,j]) op_status_count[i][j] = 0;
    endfunction

    function void write(fifo_item t);
      int op_idx;
      int status_idx;
      int accept_idx;
      int level_idx;

      sample = t;
      fifo_cg.sample();
      total_samples++;

      case ({t.wr_en, t.rd_en})
        2'b00: op_idx = 0;
        2'b01: op_idx = 1;
        2'b10: op_idx = 2;
        default: op_idx = 3;
      endcase
      op_count[op_idx]++;

      if (t.pre_empty) status_idx = 0;
      else if (t.pre_full) status_idx = 2;
      else status_idx = 1;
      pre_status_count[status_idx]++;
      op_status_count[op_idx][status_idx]++;

      accept_idx = {t.wr_accepted, t.rd_accepted};
      accept_count[accept_idx]++;

      if (t.level == 0) level_idx = 0;
      else if (t.level < DEPTH/2) level_idx = 1;
      else if (t.level == DEPTH/2) level_idx = 2;
      else if (t.level < DEPTH) level_idx = 3;
      else level_idx = 4;
      post_level_count[level_idx]++;
    endfunction

    function void report_phase(uvm_phase phase);
      real cov_pct;
      super.report_phase(phase);
      cov_pct = fifo_cg.get_inst_coverage();

      `uvm_info("FIFO_COVERAGE", "========== FUNCTIONAL COVERAGE REPORT ==========", UVM_NONE)
      `uvm_info("FIFO_COVERAGE", $sformatf("Monitored transactions : %0d", total_samples), UVM_NONE)
      `uvm_info("FIFO_COVERAGE", $sformatf("Functional coverage    : %0.2f%%", cov_pct), UVM_NONE)
      `uvm_info("FIFO_COVERAGE", "Operation bins (request): idle/read/write/simultaneous", UVM_NONE)
      `uvm_info("FIFO_COVERAGE", $sformatf("  %0d / %0d / %0d / %0d", op_count[0], op_count[1], op_count[2], op_count[3]), UVM_NONE)
      `uvm_info("FIFO_COVERAGE", "Pre-edge status bins: empty/partial/full", UVM_NONE)
      `uvm_info("FIFO_COVERAGE", $sformatf("  %0d / %0d / %0d", pre_status_count[0], pre_status_count[1], pre_status_count[2]), UVM_NONE)
      `uvm_info("FIFO_COVERAGE", "Post-edge occupancy bins: empty/low/half/high/full", UVM_NONE)
      `uvm_info("FIFO_COVERAGE", $sformatf("  %0d / %0d / %0d / %0d / %0d", post_level_count[0], post_level_count[1], post_level_count[2], post_level_count[3], post_level_count[4]), UVM_NONE)
      `uvm_info("FIFO_COVERAGE", "Accepted-operation bins: neither/read-only/write-only/both", UVM_NONE)
      `uvm_info("FIFO_COVERAGE", $sformatf("  %0d / %0d / %0d / %0d", accept_count[0], accept_count[1], accept_count[2], accept_count[3]), UVM_NONE)
      `uvm_info("FIFO_COVERAGE", "Operation x PRE-edge status: columns empty/partial/full", UVM_NONE)
      for (int i = 0; i < 4; i++)
        `uvm_info("FIFO_COVERAGE", $sformatf("  operation[%0d]: %0d / %0d / %0d", i, op_status_count[i][0], op_status_count[i][1], op_status_count[i][2]), UVM_NONE)
      `uvm_info("FIFO_COVERAGE", "=================================================", UVM_NONE)
    endfunction
  endclass

  // --------------------------------------------------------------------------
  // Environment
  // --------------------------------------------------------------------------
  class fifo_env extends uvm_env;
    `uvm_component_utils(fifo_env)
    fifo_agent      agent;
    fifo_scoreboard sb;
    fifo_coverage   cov;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      agent = fifo_agent::type_id::create("agent", this);
      sb    = fifo_scoreboard::type_id::create("sb", this);
      cov   = fifo_coverage::type_id::create("cov", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);
      agent.mon.ap.connect(sb.analysis_export);
      agent.mon.ap.connect(cov.analysis_export);
    endfunction
  endclass

  // --------------------------------------------------------------------------
  // Sequence helper base
  // --------------------------------------------------------------------------
  class fifo_sequence_base extends uvm_sequence #(fifo_item);
    `uvm_object_utils(fifo_sequence_base)
    function new(string name = "fifo_sequence_base");
      super.new(name);
    endfunction

    task send(bit wr, bit rd, bit [DATA_WIDTH-1:0] data);
      fifo_item req;
      req = fifo_item::type_id::create("req");
      start_item(req);
      req.wr_en   = wr;
      req.rd_en   = rd;
      req.wr_data = data;
      finish_item(req);
    endtask
  endclass

  // --------------------------------------------------------------------------
  // Directed boundary and pointer-wrap traffic
  // --------------------------------------------------------------------------
  class fifo_directed_sequence extends fifo_sequence_base;
    `uvm_object_utils(fifo_directed_sequence)
    function new(string name = "fifo_directed_sequence");
      super.new(name);
    endfunction

    task body();
      int i;
      // Fill the FIFO exactly to full.
      for (i = 0; i < DEPTH; i++) send(1'b1, 1'b0, DATA_WIDTH'(i));

      // Attempt writes while full: all must be rejected.
      repeat (3) send(1'b1, 1'b0, 8'hE1);

      // At full, simultaneous read/write accepts both operations.
      repeat (2) send(1'b1, 1'b1, 8'hA0 + DATA_WIDTH'(i++));

      // Drain to empty, then explicitly attempt reads while empty.
      repeat (DEPTH) send(1'b0, 1'b1, '0);
      repeat (2) send(1'b0, 1'b1, '0);

      // At empty, simultaneous read/write accepts the write only.
      send(1'b1, 1'b1, 8'h5A);
      send(1'b0, 1'b1, '0);

      // Repeated complete fill/drain cycles force both pointers through wrap.
      repeat (2) begin
        for (i = 0; i < DEPTH; i++) send(1'b1, 1'b0, 8'h30 + DATA_WIDTH'(i));
        for (i = 0; i < DEPTH; i++) send(1'b0, 1'b1, '0);
      end
    endtask
  endclass

  // --------------------------------------------------------------------------
  // Constrained-random traffic followed by a guaranteed drain
  // --------------------------------------------------------------------------
  class fifo_random_sequence extends fifo_sequence_base;
    `uvm_object_utils(fifo_random_sequence)
    int unsigned count = 300;

    function new(string name = "fifo_random_sequence");
      super.new(name);
    endfunction

    task body();
      fifo_item req;
      repeat (count) begin
        req = fifo_item::type_id::create("random_req");
        start_item(req);
        if (!req.randomize())
          `uvm_fatal("RAND", "fifo_item randomization failed")
        finish_item(req);
      end

      // No writes during drain; DEPTH+2 read attempts are sufficient.
      repeat (DEPTH + 2) send(1'b0, 1'b1, '0);
    endtask
  endclass

  // --------------------------------------------------------------------------
  // Test: directed corner cases first, then constrained-random traffic
  // --------------------------------------------------------------------------
  class fifo_base_test extends uvm_test;
    `uvm_component_utils(fifo_base_test)
    fifo_env env;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = fifo_env::type_id::create("env", this);
    endfunction

    task run_phase(uvm_phase phase);
      fifo_directed_sequence directed_seq;
      fifo_random_sequence  random_seq;

      phase.raise_objection(this);
      directed_seq = fifo_directed_sequence::type_id::create("directed_seq");
      random_seq   = fifo_random_sequence::type_id::create("random_seq");
      directed_seq.start(env.agent.sqr);
      random_seq.start(env.agent.sqr);
      repeat (2) @(posedge env.agent.mon.vif.clk);
      phase.drop_objection(this);
    endtask
  endclass

endpackage