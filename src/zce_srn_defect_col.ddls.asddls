@EndUserText.label: 'SRN - Defect Columns'
@ObjectModel.query.implementedBy: 'ABAP:ZCL_SRN_INSP_QUERY'
define custom entity ZCE_SRN_DEFECT_COL
{
  key ColumnNo           : abap.int4;
      ColumnHeader       : abap.char(60);
      SlotField          : abap.char(5);
      
      
            EntryDate          : abap.dats;          // Entry Date filter
      Shift              : abap.char(20);      // Shift A / B / C
            Report             : abap.char(10);      // CUTSHELL / ASSEMBLY (filter only)

      // same filter fields as the report
      Plant              : abap.char(12);
      Material           : abap.char(40);
      LotDate            : abap.dats;
      StartDate          : abap.dats;          // Inspection Date filter
      InspectionLot      : abap.char(12);
      ManufacturingOrder : abap.char(12);
      Batch              : abap.char(10);
      InspParameter      : abap.char(80);
      DefectReason       : abap.char(60);
      StorageLocation    : abap.char(4);
      StorLocVersion     : abap.char(9);
      Category           : abap.char(10);      // SOLID / HOLLOW
      SerialDetails      : abap_boolean;
}
