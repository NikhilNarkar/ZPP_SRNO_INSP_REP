@EndUserText.label: 'Serial No. Inspection Report'
@ObjectModel.query.implementedBy: 'ABAP:ZCL_SRN_INSP_QUERY'
define custom entity ZCE_SRN_INSP_RPT
{
  key ReportRowNo        : abap.int4;
      RowType            : abap.char(10);
      RowCriticality     : abap.int1;
      RejPctCriticality  : abap.int1;
      ResultCriticality  : abap.int1;

      Plant              : abap.char(12);
      PlantName          : abap.char(40);
      Material           : abap.char(40);
      MaterialName       : abap.char(80);
      LotDate            : abap.dats;
      InspectionLot      : abap.char(12);
      ManufacturingOrder : abap.char(12);
      Batch              : abap.char(10);
      StorageLocation    : abap.char(4);
      StorLocVersion     : abap.char(9);
      StartDate          : abap.dats;
      EndDate            : abap.dats;
      PerUnitWeight      : abap.char(10);
      PerUnitWeightMT    : abap.char(15);
      
            ActualQtyWtKG      : abap.char(20);
      ActualQtyWtMT      : abap.char(20);
      
      
            Shift              : abap.char(20);
      StartTime          : abap.char(255);
      EntryDate          : abap.dats;          // filter only

      InspParameter      : abap.char(80);
      InspectorName      : abap.char(255);
      TestingValue       : abap.char(40);

      InspectionQty      : abap.dec(15,0);
      ActualQty          : abap.dec(15,0);
      DefectQty          : abap.dec(15,0);
      GoodQty            : abap.dec(15,0);
      GoodQtyWtKG        : abap.char(20);
      GoodQtyWtMT        : abap.char(20);
      RejQtyWtKG         : abap.char(20);
      RejQtyWtMT         : abap.char(20);
      RejectionPct       : abap.dec(7,2);
      
            Report             : abap.char(10);      // CUTSHELL / ASSEMBLY (filter only)

      // ---- serial level (only on SERIAL rows)
      SrNo               : abap.char(40);      // full serial number (e.g. 950001-1126)
      TestResultValue    : abap.char(40);
      ResultText         : abap.char(20);
      DefectReason       : abap.char(60);
      MachineValue       : abap.char(40);
      InspStartDate      : abap.dats;
      InspStartTime      : abap.char(8);
      InspEndDate        : abap.dats;
      InspEndTime        : abap.char(8);

      // ---- filter only
      SerialDetails      : abap_boolean;
      Category           : abap.char(10);      // SOLID / HOLLOW

      // ---- dynamic defect slots (header from ZCE_SRN_DEFECT_COL), R40 = Other Reasons
      R01 : abap.char(10);  R02 : abap.char(10);  R03 : abap.char(10);  R04 : abap.char(10);  R05 : abap.char(10);
      R06 : abap.char(10);  R07 : abap.char(10);  R08 : abap.char(10);  R09 : abap.char(10);  R10 : abap.char(10);
      R11 : abap.char(10);  R12 : abap.char(10);  R13 : abap.char(10);  R14 : abap.char(10);  R15 : abap.char(10);
      R16 : abap.char(10);  R17 : abap.char(10);  R18 : abap.char(10);  R19 : abap.char(10);  R20 : abap.char(10);
      R21 : abap.char(10);  R22 : abap.char(10);  R23 : abap.char(10);  R24 : abap.char(10);  R25 : abap.char(10);
      R26 : abap.char(10);  R27 : abap.char(10);  R28 : abap.char(10);  R29 : abap.char(10);  R30 : abap.char(10);
      R31 : abap.char(10);  R32 : abap.char(10);  R33 : abap.char(10);  R34 : abap.char(10);  R35 : abap.char(10);
      R36 : abap.char(10);  R37 : abap.char(10);  R38 : abap.char(10);  R39 : abap.char(10);  R40 : abap.char(10);
}
