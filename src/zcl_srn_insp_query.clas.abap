CLASS zcl_srn_insp_query DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_rap_query_provider.

  PRIVATE SECTION.
    " abap_true : 2nd, 3rd ... parameter of a lot starts with the Good Qty of the previous one
    CONSTANTS c_sequential TYPE abap_bool VALUE abap_true.
    CONSTANTS c_max_slots  TYPE i VALUE 40.        " R01..R39 = defects, R40 = Other Reasons

    TYPES ty_qty TYPE p LENGTH 15 DECIMALS 3.

    TYPES: BEGIN OF ty_cnt,
             reason TYPE string,
             cnt    TYPE i,
           END OF ty_cnt,
           tt_cnt TYPE HASHED TABLE OF ty_cnt WITH UNIQUE KEY reason.

    TYPES: BEGIN OF ty_txt,
             rkey   TYPE string,
             header TYPE string,
           END OF ty_txt,
           tt_txt TYPE HASHED TABLE OF ty_txt WITH UNIQUE KEY rkey.

    TYPES: BEGIN OF ty_col,
             slot   TYPE string,
             rkey   TYPE string,
             header TYPE string,
           END OF ty_col,
           tt_col TYPE STANDARD TABLE OF ty_col WITH EMPTY KEY.

    TYPES tt_raw    TYPE STANDARD TABLE OF zi_srn_insp_raw WITH EMPTY KEY.
    TYPES tt_report TYPE STANDARD TABLE OF zce_srn_insp_rpt WITH EMPTY KEY.
    TYPES tt_cols   TYPE STANDARD TABLE OF zce_srn_defect_col WITH EMPTY KEY.

    TYPES: BEGIN OF ty_num,
             defects TYPE tt_cnt,
             serials TYPE tt_report,                         " serial rows of the parameter
             unit_wt TYPE ty_qty,
             good_wt TYPE ty_qty,
             lot_key TYPE zi_srn_insp_raw-InspectionLot,
             prod_grp TYPE zi_srn_insp_raw-ProductGroup,     " H150 -> Good = Insp - Rejected
             good_sum TYPE ty_qty,                           " grand total good = sum of lot totals
             rej_wt   TYPE ty_qty,                           " rejected weight (KG)
             act_wt   TYPE ty_qty,                           " actual weight (KG)
           END OF ty_num.

    TYPES BEGIN OF ty_row.
    INCLUDE TYPE zce_srn_insp_rpt.
    TYPES n TYPE ty_num.
    TYPES END OF ty_row.

    TYPES tt_rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.

    DATA mv_details    TYPE abap_bool.
    DATA mv_rec_filter TYPE abap_bool.                 " Entry Date / Shift filter active (works per serial)
        DATA mv_hollow     TYPE abap_bool.                 " Category = Hollow selected
    DATA mv_def_filter TYPE abap_bool.                 " Defect Reason filter active
    DATA mt_sel_def    TYPE tt_txt.                    " selected defect reasons (rkey = norm, header = text)
    DATA mv_show_other TYPE abap_bool.
    DATA mt_cols       TYPE tt_col.
    DATA mt_txt        TYPE tt_txt.

    METHODS read_raw_data
      IMPORTING io_request    TYPE REF TO if_rap_query_request
      RETURNING VALUE(rt_raw) TYPE tt_raw.

    METHODS build_parameter_rows
      IMPORTING it_raw         TYPE tt_raw
      RETURNING VALUE(rt_rows) TYPE tt_rows.

    METHODS build_report_with_totals
      IMPORTING it_rows       TYPE tt_rows
      RETURNING VALUE(rt_out) TYPE tt_rows.

    METHODS build_columns
      IMPORTING is_grand TYPE ty_row.

    METHODS has_sel_defect
      IMPORTING is_row        TYPE ty_row
      RETURNING VALUE(rv_yes) TYPE abap_bool.

    METHODS add_defect
      IMPORTING iv_reason TYPE csequence
                iv_cnt    TYPE i
      CHANGING  ct_cnt    TYPE tt_cnt.

    METHODS other_count
      IMPORTING is_row        TYPE ty_row
      RETURNING VALUE(rv_cnt) TYPE i.

    METHODS norm
      IMPORTING iv_text       TYPE csequence
      RETURNING VALUE(rv_key) TYPE string.

    METHODS add_to_total
      IMPORTING is_row   TYPE ty_row
      CHANGING  cs_total TYPE ty_row.

    METHODS finalize_row
      CHANGING cs_row TYPE ty_row.

    METHODS append_text
      IMPORTING iv_add  TYPE csequence
      CHANGING  cv_text TYPE csequence.

    METHODS to_output
      IMPORTING is_row        TYPE ty_row
      RETURNING VALUE(rs_out) TYPE zce_srn_insp_rpt.

    METHODS test_result_text
      IMPORTING is_val        TYPE zi_srn_insp_raw
      RETURNING VALUE(rv_txt) TYPE string.

    METHODS time_txt
      IMPORTING iv_time       TYPE t
      RETURNING VALUE(rv_txt) TYPE string.

    METHODS num_txt
      IMPORTING iv_num        TYPE i
      RETURNING VALUE(rv_txt) TYPE string.

    METHODS fmt_qty
      IMPORTING iv_qty        TYPE ty_qty
      RETURNING VALUE(rv_txt) TYPE string.

    " product groups with the special Solid Core logic (H150 / H139)
    METHODS is_spl
      IMPORTING iv_grp        TYPE csequence
      RETURNING VALUE(rv_yes) TYPE abap_bool.

          " Hollow rule (only with Category = Hollow): Good = Insp - Rejected, Actual = lot Actual for every parameter
    METHODS is_hollow
      IMPORTING iv_grp        TYPE csequence
      RETURNING VALUE(rv_yes) TYPE abap_bool.
ENDCLASS.



CLASS ZCL_SRN_INSP_QUERY IMPLEMENTATION.


  METHOD if_rap_query_provider~select.
    io_request->get_sort_elements( ).
    DATA(lv_offset)    = io_request->get_paging( )->get_offset( ).
    DATA(lv_page_size) = io_request->get_paging( )->get_page_size( ).

    CLEAR mt_txt.
    DATA(lt_raw)   = read_raw_data( io_request ).
    DATA(lt_param) = build_parameter_rows( lt_raw ).
    DATA(lt_rows)  = build_report_with_totals( lt_param ).

    DATA ls_grand TYPE ty_row.
    READ TABLE lt_rows INTO ls_grand WITH KEY rowtype = 'GRANDTOTAL'.
    build_columns( ls_grand ).

    " ================= entity 1 : defect column list =================
    IF io_request->get_entity_id( ) = 'ZCE_SRN_DEFECT_COL'.
      DATA lt_cols TYPE tt_cols.
      LOOP AT mt_cols INTO DATA(ls_col).
        APPEND VALUE #( columnno     = lines( lt_cols ) + 1
                        columnheader = ls_col-header
                        slotfield    = ls_col-slot ) TO lt_cols.
      ENDLOOP.
      IF mv_show_other = abap_true.
        APPEND VALUE #( columnno     = lines( lt_cols ) + 1
                        columnheader = 'Other Reasons'
                        slotfield    = |R{ c_max_slots }| ) TO lt_cols.
      ENDIF.
      IF io_request->is_total_numb_of_rec_requested( ).
        io_response->set_total_number_of_records( lines( lt_cols ) ).
      ENDIF.
      IF io_request->is_data_requested( ).
        io_response->set_data( lt_cols ).
      ENDIF.
      RETURN.
    ENDIF.

    " ================= entity 2 : report =================
    DATA lt_report TYPE tt_report.
    LOOP AT lt_rows INTO DATA(ls_r).
      DATA(ls_o) = to_output( ls_r ).
      ls_o-reportrowno = lines( lt_report ) + 1.
      APPEND ls_o TO lt_report.
    ENDLOOP.

    IF io_request->is_total_numb_of_rec_requested( ).
      io_response->set_total_number_of_records( lines( lt_report ) ).
    ENDIF.

    IF io_request->is_data_requested( ).
      DATA lt_page TYPE tt_report.
      DATA(lv_from) = CONV i( lv_offset ) + 1.
      DATA(lv_max)  = COND i( WHEN lv_page_size = if_rap_query_paging=>page_size_unlimited
                              THEN lines( lt_report )
                              ELSE CONV i( lv_page_size ) ).
      LOOP AT lt_report INTO DATA(ls_page) FROM lv_from.
        IF lines( lt_page ) >= lv_max.
          EXIT.
        ENDIF.
        APPEND ls_page TO lt_page.
      ENDLOOP.
      io_response->set_data( lt_page ).
    ENDIF.
  ENDMETHOD.


  METHOD read_raw_data.
    DATA: lt_filter  TYPE if_rap_query_filter=>tt_name_range_pairs,
          r_plant    TYPE RANGE OF zi_srn_insp_raw-Plant,
          r_material TYPE RANGE OF zi_srn_insp_raw-Material,
          r_lot      TYPE RANGE OF zi_srn_insp_raw-InspectionLot,
          r_lotdate  TYPE RANGE OF zi_srn_insp_raw-LotDate,
          r_order    TYPE RANGE OF zi_srn_insp_raw-ManufacturingOrder,
          r_batch    TYPE RANGE OF zi_srn_insp_raw-Batch,
          r_param    TYPE RANGE OF zi_srn_insp_raw-InspParameter,
          r_sloc     TYPE RANGE OF zi_srn_insp_raw-StorageLocation,
          r_slocver  TYPE RANGE OF zi_srn_insp_raw-StorLocVersion,
          r_idate    TYPE RANGE OF zi_srn_insp_raw-InspCreationDate,  " Inspection Date (creation date of the result value)
          r_pgrp     TYPE RANGE OF zi_srn_insp_raw-ProductGroup,
          r_edate    TYPE RANGE OF zi_srn_insp_raw-InspStartDate,     " Entry Date (serial start date)
          r_shift    TYPE RANGE OF zi_srn_insp_raw-Shift,             " Shift A / B / C
          r_sup      TYPE RANGE OF zi_srn_insp_raw-ProductionSupervisor.   " Report Cutshell / Assembly

    CLEAR: mv_details, mt_sel_def, mv_rec_filter, mv_hollow.

    TRY.
        lt_filter = io_request->get_filter( )->get_as_ranges( ).
      CATCH cx_rap_query_filter_no_range.
        CLEAR lt_filter.
    ENDTRY.

    LOOP AT lt_filter INTO DATA(ls_filter).
      CASE ls_filter-name.
        WHEN 'PLANT'.              r_plant    = CORRESPONDING #( ls_filter-range ).
        WHEN 'MATERIAL'.           r_material = CORRESPONDING #( ls_filter-range ).
        WHEN 'INSPECTIONLOT'.      r_lot      = CORRESPONDING #( ls_filter-range ).
        WHEN 'LOTDATE'.            r_lotdate  = CORRESPONDING #( ls_filter-range ).
        WHEN 'MANUFACTURINGORDER'. r_order    = CORRESPONDING #( ls_filter-range ).
        WHEN 'BATCH'.              r_batch    = CORRESPONDING #( ls_filter-range ).
        WHEN 'INSPPARAMETER'.      r_param    = CORRESPONDING #( ls_filter-range ).
        WHEN 'STORAGELOCATION'.    r_sloc     = CORRESPONDING #( ls_filter-range ).
        WHEN 'STORLOCVERSION'.     r_slocver  = CORRESPONDING #( ls_filter-range ).
        WHEN 'STARTDATE'.          r_idate    = CORRESPONDING #( ls_filter-range ).   " Inspection Date
        WHEN 'ENTRYDATE'.          r_edate    = CORRESPONDING #( ls_filter-range ).   " Entry Date
        WHEN 'SHIFT'.              r_shift    = CORRESPONDING #( ls_filter-range ).   " Shift A / B / C
        WHEN 'CATEGORY'.
          LOOP AT ls_filter-range INTO DATA(ls_cat).
            CASE to_upper( ls_cat-low ).
              WHEN 'SOLID'.                                                       " Solid Core
                APPEND VALUE #( sign = 'I' option = 'EQ' low = 'H139' ) TO r_pgrp.
                APPEND VALUE #( sign = 'I' option = 'EQ' low = 'H150' ) TO r_pgrp.
              WHEN 'HOLLOW'.                                                      " Hollow
                APPEND VALUE #( sign = 'I' option = 'EQ' low = 'H141' ) TO r_pgrp.
                APPEND VALUE #( sign = 'I' option = 'EQ' low = 'H152' ) TO r_pgrp.
                mv_hollow = abap_true.
            ENDCASE.
          ENDLOOP.
        WHEN 'REPORT'.
          " Cutshell = production supervisor ZP8 / YP8,  Assembly = all others
          LOOP AT ls_filter-range INTO DATA(ls_rep).
            CASE to_upper( ls_rep-low ).
              WHEN 'CUTSHELL'.
                APPEND VALUE #( sign = 'I' option = 'EQ' low = 'ZP8' ) TO r_sup.
                APPEND VALUE #( sign = 'I' option = 'EQ' low = 'YP8' ) TO r_sup.
              WHEN 'ASSEMBLY'.
                APPEND VALUE #( sign = 'E' option = 'EQ' low = 'ZP8' ) TO r_sup.
                APPEND VALUE #( sign = 'E' option = 'EQ' low = 'YP8' ) TO r_sup.
            ENDCASE.
          ENDLOOP.
        WHEN 'SERIALDETAILS'.
          mv_details = xsdbool( line_exists( ls_filter-range[ low = 'X' ] )
                             OR line_exists( ls_filter-range[ low = 'true' ] ) ).
        WHEN 'DEFECTREASON'.
          " not used in the SELECT (that would cut the lot quantities) - applied on rows later
          LOOP AT ls_filter-range INTO DATA(ls_dr) WHERE low IS NOT INITIAL.
            INSERT VALUE #( rkey = norm( ls_dr-low ) header = ls_dr-low ) INTO TABLE mt_sel_def.
          ENDLOOP.
      ENDCASE.
    ENDLOOP.

    mv_def_filter = xsdbool( mt_sel_def IS NOT INITIAL ).
    " Entry Date / Shift select single serials -> quantities are counted from those serials
    mv_rec_filter = xsdbool( r_edate IS NOT INITIAL OR r_shift IS NOT INITIAL ).

    " ---- Storage Location 'BOTH' = NEW + OLD
    IF line_exists( r_slocver[ low = 'BOTH' ] ).
      DELETE r_slocver WHERE low = 'BOTH'.
      APPEND VALUE #( sign = 'I' option = 'EQ' low = 'NEW' ) TO r_slocver.
      APPEND VALUE #( sign = 'I' option = 'EQ' low = 'OLD' ) TO r_slocver.
    ENDIF.

    LOOP AT r_lot ASSIGNING FIELD-SYMBOL(<lot>) WHERE option <> 'CP'.
      <lot>-low = |{ <lot>-low ALPHA = IN }|.
      IF <lot>-high IS NOT INITIAL.
        <lot>-high = |{ <lot>-high ALPHA = IN }|.
      ENDIF.
    ENDLOOP.
    LOOP AT r_order ASSIGNING FIELD-SYMBOL(<ord>) WHERE option <> 'CP'.
      <ord>-low = |{ <ord>-low ALPHA = IN }|.
      IF <ord>-high IS NOT INITIAL.
        <ord>-high = |{ <ord>-high ALPHA = IN }|.
      ENDIF.
    ENDLOOP.

    IF r_idate IS INITIAL.
      SELECT * FROM zi_srn_insp_raw
        WHERE Plant              IN @r_plant
          AND Material           IN @r_material
          AND InspectionLot      IN @r_lot
          AND LotDate            IN @r_lotdate
          AND ManufacturingOrder IN @r_order
          AND Batch              IN @r_batch
          AND InspParameter      IN @r_param
          AND StorageLocation    IN @r_sloc
          AND StorLocVersion     IN @r_slocver
          AND ProductGroup       IN @r_pgrp
          AND InspStartDate      IN @r_edate
          AND Shift              IN @r_shift
          AND ProductionSupervisor IN @r_sup
        ORDER BY Plant, Material, LotDate, InspectionLot,
                 InspPlanOperationInternalID, InspectionCharacteristic,
                 InspectionResultItem, InspResultValueInternalID
        INTO TABLE @rt_raw.
    ELSE.
      " Inspection Date: whole lots that have a result value CREATED in the date range
      "                 (I_InspectionResultValue-CreationDate)
      SELECT * FROM zi_srn_insp_raw
        WHERE Plant              IN @r_plant
          AND Material           IN @r_material
          AND InspectionLot      IN @r_lot
          AND LotDate            IN @r_lotdate
          AND ManufacturingOrder IN @r_order
          AND Batch              IN @r_batch
          AND InspParameter      IN @r_param
          AND StorageLocation    IN @r_sloc
          AND StorLocVersion     IN @r_slocver
          AND ProductGroup       IN @r_pgrp
          AND InspStartDate      IN @r_edate
          AND Shift              IN @r_shift
          AND ProductionSupervisor IN @r_sup
          AND InspectionLot      IN ( SELECT InspectionLot FROM zi_srn_insp_raw
                                        WHERE InspCreationDate IN @r_idate )
        ORDER BY Plant, Material, LotDate, InspectionLot,
                 InspPlanOperationInternalID, InspectionCharacteristic,
                 InspectionResultItem, InspResultValueInternalID
        INTO TABLE @rt_raw.
    ENDIF.
  ENDMETHOD.


  METHOD build_parameter_rows.
    DATA lv_wt_mt TYPE p LENGTH 13 DECIMALS 3.

    " one row per Inspection Lot + Operation + Testing Parameter
    LOOP AT it_raw INTO DATA(ls_raw)
         GROUP BY ( lot = ls_raw-InspectionLot
                    op  = ls_raw-InspPlanOperationInternalID
                    chr = ls_raw-InspectionCharacteristic )
         INTO DATA(lo_group).

      DATA(ls_row)   = VALUE ty_row( ).
      DATA(lv_first) = abap_true.
      DATA(lv_cnt_all) = 0.                              " serials of the parameter
      DATA(lv_cnt_rej) = 0.                              " rejected serials of the parameter

      LOOP AT GROUP lo_group INTO DATA(ls_val).
        IF lv_first = abap_true.
          lv_first = abap_false.
          ls_row = VALUE #( rowtype            = 'DETAIL'
                            rowcriticality     = 0
                            plant              = ls_val-Plant
                            plantname          = ls_val-PlantName
                            material           = ls_val-Material
                            materialname       = ls_val-MaterialName
                            lotdate            = ls_val-LotDate
                            inspectionlot      = |{ ls_val-InspectionLot ALPHA = OUT }|
                            manufacturingorder = |{ ls_val-ManufacturingOrder ALPHA = OUT }|
                            batch              = ls_val-Batch
                            storagelocation    = ls_val-StorageLocation
                            storlocversion     = ls_val-StorLocVersion
                            startdate          = ls_val-InspStartDate
                            enddate            = ls_val-InspEndDate
                            inspparameter      = ls_val-InspParameter
                             testingvalue       = ls_val-TestingValue
                            inspectionqty      = ls_val-InspectionQty
                            actualqty          = ls_val-ActualQty
                            defectqty          = ls_val-CharDefects
                            n = VALUE #( unit_wt  = ls_val-PerUnitWeight
                                         lot_key  = ls_val-InspectionLot
                                         prod_grp = ls_val-ProductGroup ) ).

          IF ls_val-PerUnitWeight IS NOT INITIAL.
            ls_row-perunitweight   = |{ CONV i( ls_val-PerUnitWeight ) }|.
            lv_wt_mt               = ls_val-PerUnitWeight / 1000.
            ls_row-perunitweightmt = |{ lv_wt_mt }|.
          ENDIF.
        ENDIF.

              " inspector of the parameter (I_InspectionResult-Inspector)
        append_text( EXPORTING iv_add = ls_val-InspectorName CHANGING cv_text = ls_row-inspectorname ).

        " shift + start time of the serials (e.g. "A, B" / "06:30:00, 17:01:19")
        append_text( EXPORTING iv_add = ls_val-Shift CHANGING cv_text = ls_row-shift ).
        append_text( EXPORTING iv_add = time_txt( ls_val-InspStartTime ) CHANGING cv_text = ls_row-starttime ).

        lv_cnt_all += 1.
        IF ls_val-ValuationResult = 'R'.
          lv_cnt_rej += 1.
        ENDIF.

        " defect count per reason = rejected serials
        IF ls_val-ValuationResult = 'R'.
          add_defect( EXPORTING iv_reason = ls_val-DefectReason
                                iv_cnt    = COND i( WHEN ls_val-ValueDefects > 0
                                                    THEN CONV i( ls_val-ValueDefects )
                                                    ELSE 1 )
                      CHANGING  ct_cnt    = ls_row-n-defects ).
        ENDIF.

        " serial row (shown with "Show Serial Details")
        DATA(ls_ser) = VALUE zce_srn_insp_rpt(
            rowtype         = 'SERIAL'
            srno            = |{ ls_val-InspectionResultItem ALPHA = OUT }|
            testresultvalue = test_result_text( ls_val )
            defectreason    = ls_val-DefectReason
            machinevalue    = |{ ls_val-InspName ALPHA = OUT }|
            inspectorname   = ls_val-inspectorname
            inspstartdate   = ls_val-InspStartDate
            inspstarttime   = time_txt( ls_val-InspStartTime )
            starttime       = time_txt( ls_val-InspStartTime )
            shift           = ls_val-Shift
            inspenddate     = ls_val-InspEndDate
            inspendtime     = time_txt( ls_val-InspEndTime ) ).
        CASE ls_val-ValuationResult.
          WHEN 'A'.
            ls_ser-resulttext        = 'Accepted'.
            ls_ser-resultcriticality = 3.
          WHEN 'R'.
            ls_ser-resulttext        = 'Rejected'.
            ls_ser-resultcriticality = 1.
        ENDCASE.
        APPEND ls_ser TO ls_row-n-serials.
      ENDLOOP.

      " Entry Date / Shift filter: only some serials of the parameter are selected
      " -> Actual / Insp / Rejected Qty = counted from these serials
      IF mv_rec_filter = abap_true.
        ls_row-actualqty     = lv_cnt_all.
        ls_row-inspectionqty = lv_cnt_all.
        ls_row-defectqty     = lv_cnt_rej.
      ENDIF.

      finalize_row( CHANGING cs_row = ls_row ).
      APPEND ls_row TO rt_rows.
    ENDLOOP.
  ENDMETHOD.


  METHOD build_report_with_totals.
    DATA: ls_grand        TYPE ty_row,
          ls_lot_tot      TYPE ty_row,
          lv_prev_mat     TYPE ty_row-material,
          lv_lot          TYPE zi_srn_insp_raw-InspectionLot,
          lv_unit_wt      TYPE ty_qty,
          lv_first_in_lot TYPE abap_bool,
          lv_lot_shown    TYPE abap_bool,
          lv_prev_good    TYPE ty_row-goodqty,
          lv_prev_rej     TYPE ty_row-defectqty,
          lv_lot_actual   TYPE ty_row-actualqty,
          lv_lot_insp     TYPE ty_row-inspectionqty,
          lv_lot_good     TYPE ty_row-goodqty.             " sum of the parameters' Good Qty

    LOOP AT it_rows INTO DATA(ls_p) GROUP BY ls_p-plant INTO DATA(lo_plant).
      DATA(lv_first_plant_row) = abap_true.
      CLEAR lv_prev_mat.

      " ---- one group per INSPECTION LOT
      LOOP AT GROUP lo_plant INTO DATA(ls_l) GROUP BY ls_l-n-lot_key INTO DATA(lo_lot).
        CLEAR: ls_lot_tot, lv_lot, lv_unit_wt, lv_prev_good, lv_prev_rej, lv_lot_actual, lv_lot_insp,
               lv_lot_good, lv_lot_shown.
        lv_first_in_lot = abap_true.

        LOOP AT GROUP lo_lot INTO DATA(ls_row).
          lv_lot = ls_row-n-lot_key.
          IF lv_unit_wt IS INITIAL.
            lv_unit_wt = ls_row-n-unit_wt.
          ENDIF.

          " ---- sequential flow inside the lot (always on ALL parameters)
          IF lv_first_in_lot = abap_true.
            lv_lot_actual   = ls_row-actualqty.
            lv_lot_insp     = ls_row-inspectionqty.
            lv_first_in_lot = abap_false.
                     ELSEIF c_sequential = abap_true AND mv_rec_filter = abap_false.   " no chain with Entry Date / Shift
            IF is_hollow( ls_row-n-prod_grp ) = abap_true.
              ls_row-actualqty = lv_lot_actual.          " Hollow : every parameter keeps the lot's first Actual Qty
            ELSEIF ls_row-n-prod_grp = 'H150'.
              ls_row-actualqty = lv_prev_rej.            " H150 : next parameter starts with previous Rejected Qty
            ELSE.
              ls_row-actualqty = lv_prev_good.           " H139 + others : next parameter starts with previous Good Qty
            ENDIF.
            finalize_row( CHANGING cs_row = ls_row ).
          ENDIF.
          lv_prev_good = ls_row-goodqty.
          lv_prev_rej  = ls_row-defectqty.
          lv_lot_good += ls_row-goodqty.

          " lot total always over the full lot
          add_to_total( EXPORTING is_row = ls_row CHANGING cs_total = ls_lot_tot ).

          " ---- defect filter: show only parameters that have a selected defect
          IF mv_def_filter = abap_true AND has_sel_defect( ls_row ) = abap_false.
            CONTINUE.
          ENDIF.
          lv_lot_shown = abap_true.

          IF lv_first_plant_row = abap_false.
            CLEAR: ls_row-plant, ls_row-plantname.
          ENDIF.
          lv_first_plant_row = abap_false.

          IF ls_row-material = lv_prev_mat.
            CLEAR: ls_row-material, ls_row-materialname.
          ELSE.
            lv_prev_mat = ls_row-material.
          ENDIF.

          APPEND ls_row TO rt_out.

          " ---- serial rows under the parameter (with defect filter: only serials of the selected defects)
          IF mv_details = abap_true.
            LOOP AT ls_row-n-serials INTO DATA(ls_ser).
              IF mv_def_filter = abap_true
                 AND NOT line_exists( mt_sel_def[ rkey = norm( ls_ser-defectreason ) ] ).
                CONTINUE.
              ENDIF.
              APPEND CORRESPONDING ty_row( ls_ser ) TO rt_out.
            ENDLOOP.
          ENDIF.
        ENDLOOP.

        " lot without any shown parameter -> no lot total
        IF lv_lot_shown = abap_false.
          CONTINUE.
        ENDIF.

        " ---- Lot total: start qty of the lot, defects summed
        ls_lot_tot-actualqty      = lv_lot_actual.
        ls_lot_tot-inspectionqty  = lv_lot_insp.                 " Insp Qty of the first parameter
        ls_lot_tot-n-unit_wt      = lv_unit_wt.
        ls_lot_tot-rowtype        = 'LOTTOTAL'.
        ls_lot_tot-rowcriticality = 5.
        ls_lot_tot-material       = 'LOT TOTAL'.
        ls_lot_tot-materialname   = |Lot { lv_lot ALPHA = OUT }|.

               " H150 : lot Rejected Qty = Rejected Qty of the LAST testing parameter
        "        (H139 + others: Rejected Qty = sum of all testing parameters)
        IF ls_lot_tot-n-prod_grp = 'H150'.
          ls_lot_tot-defectqty = lv_prev_rej.
        ENDIF.

        finalize_row( CHANGING cs_row = ls_lot_tot ).

        CASE ls_lot_tot-n-prod_grp.
          WHEN 'H150'.
            " lot Good Qty = sum of the parameters' Good Qty (16 + 2 = 18)
            ls_lot_tot-goodqty   = lv_lot_good.
            ls_lot_tot-n-good_wt = lv_lot_good * ls_lot_tot-n-unit_wt.
          WHEN 'H139'.
            " lot Good Qty = Good Qty of the LAST testing parameter
            ls_lot_tot-goodqty   = lv_prev_good.
            ls_lot_tot-n-good_wt = lv_prev_good * ls_lot_tot-n-unit_wt.
        ENDCASE.
        APPEND ls_lot_tot TO rt_out.

        add_to_total( EXPORTING is_row = ls_lot_tot CHANGING cs_total = ls_grand ).
      ENDLOOP.
    ENDLOOP.

    " ---- Grand total = sum of all lot totals
    IF rt_out IS NOT INITIAL.
      ls_grand-rowtype        = 'GRANDTOTAL'.
      ls_grand-rowcriticality = 2.
      ls_grand-plantname      = 'GRAND TOTAL'.
      finalize_row( CHANGING cs_row = ls_grand ).
      APPEND ls_grand TO rt_out.
    ENDIF.
  ENDMETHOD.


  METHOD has_sel_defect.
    LOOP AT mt_sel_def INTO DATA(ls_sel).
      READ TABLE is_row-n-defects INTO DATA(ls_d) WITH TABLE KEY reason = ls_sel-rkey.
      IF sy-subrc = 0 AND ls_d-cnt <> 0.
        rv_yes = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD build_columns.
    DATA: lt_list TYPE tt_col,
          lv_slot TYPE i.

    CLEAR: mt_cols, mv_show_other.

    " ---- defect filter: only the selected defects that have a value
    IF mv_def_filter = abap_true.
      LOOP AT mt_sel_def INTO DATA(ls_sel).
        READ TABLE is_grand-n-defects INTO DATA(ls_gs) WITH TABLE KEY reason = ls_sel-rkey.
        IF sy-subrc <> 0 OR ls_gs-cnt = 0.
          CONTINUE.
        ENDIF.
        DATA(ls_sc) = VALUE ty_col( rkey = ls_sel-rkey header = ls_sel-header ).
        READ TABLE mt_txt INTO DATA(ls_st) WITH TABLE KEY rkey = ls_sel-rkey.
        IF sy-subrc = 0.
          ls_sc-header = ls_st-header.
        ENDIF.
        APPEND ls_sc TO lt_list.
      ENDLOOP.
      SORT lt_list BY header.
      LOOP AT lt_list INTO ls_sc.
        IF lv_slot >= c_max_slots - 1.
          EXIT.
        ENDIF.
        lv_slot += 1.
        ls_sc-slot = |R{ lv_slot WIDTH = 2 ALIGN = RIGHT PAD = '0' }|.
        APPEND ls_sc TO mt_cols.
      ENDLOOP.
      mv_show_other = abap_false.
      RETURN.
    ENDIF.

    " every defect reason that occurs, alphabetical
    LOOP AT is_grand-n-defects INTO DATA(ls_d) WHERE cnt <> 0.
      DATA(ls_c) = VALUE ty_col( rkey = ls_d-reason header = ls_d-reason ).
      READ TABLE mt_txt INTO DATA(ls_t) WITH TABLE KEY rkey = ls_d-reason.
      IF sy-subrc = 0.
        ls_c-header = ls_t-header.
      ENDIF.
      IF ls_c-header IS INITIAL.
        ls_c-header = `No Reason`.
      ENDIF.
      APPEND ls_c TO lt_list.
    ENDLOOP.
    SORT lt_list BY header.

    LOOP AT lt_list INTO ls_c.
      IF lv_slot >= c_max_slots - 1.
        EXIT.                                            " rest goes to Other Reasons
      ENDIF.
      lv_slot += 1.
      ls_c-slot = |R{ lv_slot WIDTH = 2 ALIGN = RIGHT PAD = '0' }|.
      APPEND ls_c TO mt_cols.
    ENDLOOP.

    mv_show_other = xsdbool( other_count( is_grand ) <> 0 ).
  ENDMETHOD.


  METHOD add_defect.
    IF iv_cnt = 0.
      RETURN.
    ENDIF.
    DATA(lv_key) = norm( iv_reason ).
    IF NOT line_exists( mt_txt[ rkey = lv_key ] ).
      INSERT VALUE #( rkey = lv_key header = condense( val = CONV string( iv_reason ) ) ) INTO TABLE mt_txt.
    ENDIF.
    READ TABLE ct_cnt ASSIGNING FIELD-SYMBOL(<ls_cnt>) WITH TABLE KEY reason = lv_key.
    IF sy-subrc = 0.
      <ls_cnt>-cnt += iv_cnt.
    ELSE.
      INSERT VALUE #( reason = lv_key cnt = iv_cnt ) INTO TABLE ct_cnt.
    ENDIF.
  ENDMETHOD.


  METHOD other_count.
    LOOP AT is_row-n-defects INTO DATA(ls_d).
      IF NOT line_exists( mt_cols[ rkey = ls_d-reason ] ).
        rv_cnt += ls_d-cnt.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD norm.
    rv_key = to_upper( condense( val = CONV string( iv_text ) ) ).
  ENDMETHOD.


  METHOD add_to_total.
    IF cs_total-n-prod_grp IS INITIAL.                   " lot total gets the material's product group
      cs_total-n-prod_grp = is_row-n-prod_grp.
    ENDIF.

    cs_total-inspectionqty += is_row-inspectionqty.
    cs_total-actualqty     += is_row-actualqty.
    cs_total-defectqty     += is_row-defectqty.

    IF is_row-rowtype <> 'DETAIL'.
      cs_total-n-good_wt  += is_row-n-good_wt.           " lot weights -> grand total
      cs_total-n-good_sum += is_row-goodqty.             " lot good qty -> grand total
      cs_total-n-rej_wt   += is_row-n-rej_wt.            " lot rejected weight -> grand total
      cs_total-n-act_wt   += is_row-n-act_wt.            " lot actual weight -> grand total
    ENDIF.

    LOOP AT is_row-n-defects INTO DATA(ls_d).
      add_defect( EXPORTING iv_reason = ls_d-reason iv_cnt = ls_d-cnt
                  CHANGING  ct_cnt    = cs_total-n-defects ).
    ENDLOOP.
  ENDMETHOD.


  METHOD finalize_row.
        IF cs_row-rowtype = 'GRANDTOTAL'.
      cs_row-goodqty = cs_row-n-good_sum.                         " sum of the lot totals
    ELSEIF is_spl( cs_row-n-prod_grp ) = abap_true
        OR is_hollow( cs_row-n-prod_grp ) = abap_true.
      cs_row-goodqty = cs_row-inspectionqty - cs_row-defectqty.   " H150/H139 + Hollow : Insp - Rejected
    ELSE.
      cs_row-goodqty = cs_row-actualqty - cs_row-defectqty.       " others : Actual - Rejected
    ENDIF.
    cs_row-rejectionpct = COND #( WHEN cs_row-actualqty > 0
                                  THEN CONV decfloat34( cs_row-defectqty ) * 100 / cs_row-actualqty
                                  ELSE 0 ).
    cs_row-rejpctcriticality = COND #( WHEN cs_row-rejectionpct > 10 THEN 1
                                       WHEN cs_row-rejectionpct > 5  THEN 2
                                       ELSE 3 ).
    IF cs_row-rowtype <> 'GRANDTOTAL'.
      cs_row-n-good_wt = cs_row-goodqty   * cs_row-n-unit_wt.
      cs_row-n-rej_wt  = cs_row-defectqty * cs_row-n-unit_wt.
      cs_row-n-act_wt  = cs_row-actualqty * cs_row-n-unit_wt.
    ENDIF.
  ENDMETHOD.


  METHOD append_text.
    DATA(lv_add) = condense( CONV string( iv_add ) ).
    IF lv_add IS INITIAL OR lv_add = '-'.
      RETURN.
    ENDIF.
    DATA(lv_list) = |, { condense( CONV string( cv_text ) ) }, |.
    IF lv_list CS |, { lv_add }, |.
      RETURN.
    ENDIF.
    IF cv_text IS INITIAL.
      cv_text = lv_add.
    ELSE.
      cv_text = |{ cv_text }, { lv_add }|.
    ENDIF.
  ENDMETHOD.


  METHOD to_output.
    FIELD-SYMBOLS <lv_slot> TYPE any.
    DATA lv_name TYPE string.

    rs_out = CORRESPONDING #( is_row ).

    IF is_row-rowtype = 'SERIAL'.
      RETURN.                                            " serial rows: no quantities / defects
    ENDIF.

    " ---- defect slots
    LOOP AT mt_cols INTO DATA(ls_col).
      lv_name = ls_col-slot.
      ASSIGN COMPONENT lv_name OF STRUCTURE rs_out TO <lv_slot>.
      IF sy-subrc = 0.
        READ TABLE is_row-n-defects INTO DATA(ls_d) WITH TABLE KEY reason = ls_col-rkey.
        IF sy-subrc = 0.
          <lv_slot> = num_txt( ls_d-cnt ).
        ELSE.
          CLEAR <lv_slot>.
        ENDIF.
      ENDIF.
    ENDLOOP.

    IF mv_show_other = abap_true.
      lv_name = |R{ c_max_slots }|.
      ASSIGN COMPONENT lv_name OF STRUCTURE rs_out TO <lv_slot>.
      IF sy-subrc = 0.
        <lv_slot> = num_txt( other_count( is_row ) ).
      ENDIF.
    ENDIF.

    " ---- Actual Qty weight KG / MT
    IF is_row-n-unit_wt IS NOT INITIAL OR is_row-n-act_wt <> 0.
      DATA lv_aw_mt TYPE p LENGTH 15 DECIMALS 3.
      lv_aw_mt            = is_row-n-act_wt / 1000.
      rs_out-actualqtywtkg = fmt_qty( is_row-n-act_wt ).
      rs_out-actualqtywtmt = |{ lv_aw_mt }|.
    ENDIF.

    " ---- Good Qty weight KG / MT
    IF is_row-n-unit_wt IS NOT INITIAL OR is_row-n-good_wt <> 0.
      DATA lv_gw_mt TYPE p LENGTH 15 DECIMALS 3.
      lv_gw_mt           = is_row-n-good_wt / 1000.
      rs_out-goodqtywtkg = fmt_qty( is_row-n-good_wt ).
      rs_out-goodqtywtmt = |{ lv_gw_mt }|.
    ENDIF.

    " ---- Rejected Qty weight KG / MT
    IF is_row-n-unit_wt IS NOT INITIAL OR is_row-n-rej_wt <> 0.
      DATA lv_rw_mt TYPE p LENGTH 15 DECIMALS 3.
      lv_rw_mt           = is_row-n-rej_wt / 1000.
      rs_out-rejqtywtkg  = fmt_qty( is_row-n-rej_wt ).
      rs_out-rejqtywtmt  = |{ lv_rw_mt }|.
    ENDIF.
  ENDMETHOD.


  METHOD test_result_text.
    IF is_val-MeasuredValue = 0.
      rv_txt = is_val-DefectReason.
    ELSE.
      DATA lv_dec TYPE p LENGTH 13 DECIMALS 3.
      lv_dec = is_val-MeasuredValue.
      rv_txt = |{ lv_dec }|.
    ENDIF.
  ENDMETHOD.


  METHOD time_txt.
    rv_txt = COND #( WHEN iv_time IS INITIAL THEN `` ELSE |{ iv_time TIME = ISO }| ).
  ENDMETHOD.


  METHOD num_txt.
    rv_txt = COND #( WHEN iv_num = 0 THEN `` ELSE |{ iv_num }| ).
  ENDMETHOD.


  METHOD is_spl.
    rv_yes = xsdbool( iv_grp = 'H150' OR iv_grp = 'H139' ).
  ENDMETHOD.


    METHOD is_hollow.
    rv_yes = xsdbool( mv_hollow = abap_true AND ( iv_grp = 'H141' OR iv_grp = 'H152' ) ).
  ENDMETHOD.


  METHOD fmt_qty.
    IF frac( iv_qty ) = 0.
      rv_txt = |{ CONV i( iv_qty ) }|.
    ELSE.
      rv_txt = |{ iv_qty }|.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
