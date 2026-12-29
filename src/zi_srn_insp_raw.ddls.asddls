@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'SRNO - Inspection raw data'
define view entity ZI_SRN_INSP_RAW
  as select from    I_InspectionLot            as ip

    inner join      I_Product                  as prod    on prod.Product = ip.Material

    inner join      I_InspectionResultValue    as res     on res.InspectionLot = ip.InspectionLot

    inner join      I_InspectionResult         as inspres on  inspres.InspectionLot               = res.InspectionLot
                                                          and inspres.InspPlanOperationInternalID = res.InspPlanOperationInternalID
                                                          and inspres.InspectionCharacteristic    = res.InspectionCharacteristic

    inner join      I_InspectionCharacteristic as chr     on  chr.InspectionLot               = res.InspectionLot
                                                          and chr.InspPlanOperationInternalID = res.InspPlanOperationInternalID
                                                          and chr.InspectionCharacteristic    = res.InspectionCharacteristic

    left outer join I_InspectionSubset         as sub     on  sub.InspectionLot               = res.InspectionLot
                                                          and sub.InspPlanOperationInternalID = res.InspPlanOperationInternalID
                                                          and sub.InspectionSubsetInternalID  = res.InspectionSubsetInternalID

    left outer join I_InspectionCodeText       as txt     on  txt.InspectionCatalog   = res.CharacteristicAttributeCatalog
                                                          and txt.InspectionCodeGroup = res.CharacteristicAttributeCodeGrp
                                                          and txt.InspectionCode      = res.CharacteristicAttributeCode
                                                          and txt.Language            = $session.system_language
                                                          

    left outer join I_ProductUnitsOfMeasure    as uom     on  uom.Product         = ip.Material
                                                          and uom.AlternativeUnit = 'KG'

    left outer join I_Plant                    as plnt    on plnt.Plant = ip.Plant

    left outer join I_ProductPlantBasic        as ppb     on  ppb.Product = ip.Material
                                                          and ppb.Plant   = ip.Plant
{
  key res.InspectionLot,
  key res.InspPlanOperationInternalID,
  key res.InspectionCharacteristic,
  key res.InspResultValueInternalID,

      ip.Plant,
      plnt.PlantName,
      ip.Material,
      prod.ProductGroup,
      ppb.ProductionSupervisor,                                 // ZP8 / YP8 = cutshell materials
      ip.InspectionLotObjectText                                as MaterialName,
      ip.Batch,
      ip.ManufacturingOrder,
      ip.InspectionLotStorageLocation                           as StorageLocation,
            case
        when ip.InspectionLotStorageLocation = 'CSO1' or ip.InspectionLotStorageLocation = 'DRO1'
          or ip.InspectionLotStorageLocation = 'FGO1' or ip.InspectionLotStorageLocation = 'KLO1'
          or ip.InspectionLotStorageLocation = 'PMO1' or ip.InspectionLotStorageLocation = 'RJO1'
          or ip.InspectionLotStorageLocation = 'RWO1' or ip.InspectionLotStorageLocation = 'SFO1'
          or ip.InspectionLotStorageLocation = 'SPO1' or ip.InspectionLotStorageLocation = 'SRO1'
        then cast( 'OLD' as abap.char(9) )
        when ip.InspectionLotStorageLocation = 'CSN1' or ip.InspectionLotStorageLocation = 'DRN1'
          or ip.InspectionLotStorageLocation = 'FGN1' or ip.InspectionLotStorageLocation = 'KLN1'
          or ip.InspectionLotStorageLocation = 'PMN1' or ip.InspectionLotStorageLocation = 'RJN1'
          or ip.InspectionLotStorageLocation = 'RWN1' or ip.InspectionLotStorageLocation = 'SFN1'
          or ip.InspectionLotStorageLocation = 'SPN1' or ip.InspectionLotStorageLocation = 'SRN1'
        then cast( 'NEW' as abap.char(9) )
        else cast( 'OTHER' as abap.char(9) )
      end                                                       as StorLocVersion,
      ip.InspectionLotCreatedOn                                 as LotDate,
      ip.InspectionLotStartDate                                 as StartDate,
      ip.InspectionLotEndDate                                   as EndDate,
      uom.QuantityDenominator                                   as PerUnitWeight,
      uom.AlternativeUnit                                       as PerUnitWeightUnit,

      chr.InspectionCharacteristicText                          as InspParameter,
      res.InspectionResultItem,
      res.InspectionResultMeasuredValue                         as MeasuredValue,
      res.InspectionValuationResult                             as ValuationResult,
      txt.InspectionCodeText                                    as DefectReason,
      res.InspectionResultText,
       inspres.InspectionResultText                              as TestingValue,
      res.InspRsltFreeDefinedTestEquip                          as InspName,
      res.Inspector                                             as InspectorName,   // Name of Inspector per result value
      res.InspectionStartDate                                   as InspStartDate,
      res.CreationDate                                          as InspCreationDate,     // Inspection Date filter
      res.InspectionStartTime                                   as InspStartTime,
      res.InspectionEndDate                                     as InspEndDate,
      res.InspectionEndTime                                     as InspEndTime,

      // Shift from the inspection start time:  A = 06:00-14:00, B = 14:00-22:00, C = 22:00-06:00
      case
        when res.InspectionStartTime >= abap.tims'060000' and res.InspectionStartTime < abap.tims'140000'
        then cast( 'A' as abap.char(1) )
        when res.InspectionStartTime >= abap.tims'140000' and res.InspectionStartTime < abap.tims'220000'
        then cast( 'B' as abap.char(1) )
        else cast( 'C' as abap.char(1) )
      end                                                       as Shift,

      cast( inspres.InspResultValidValuesNumber       as abap.dec(15,3) )  as InspectionQty,
      cast( ip.InspectionLotActualQuantity as abap.dec(15,3) )  as ActualQty,
      inspres.InspRsltNonconformingValsNmbr                     as CharDefects,
      res.InspectionNumberOfDefects                             as ValueDefects
}
where
      ( ip.InspectionLotType = '04' or ip.InspectionLotType = '05' )
  and prod.ProductGroup <> 'H138'
  and prod.ProductGroup <> 'H140'
  and prod.ProductGroup <> 'H149'
  and prod.ProductGroup <> 'H151'
