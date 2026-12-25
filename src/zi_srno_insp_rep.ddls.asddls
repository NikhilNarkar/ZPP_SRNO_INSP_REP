@AbapCatalog.sqlViewName: 'ZI_CUBERSRNO'
@AbapCatalog.compiler.compareFilter: true
@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Inspection Report Cube'
@VDM.viewType: #COMPOSITE
@Analytics.dataCategory: #CUBE

define view zi_srno_insp_rep
  as select from    I_InspectionLot            as ip
  inner join      I_Product                  as prod    on prod.Product = ip.Material
    inner join I_ProductUnitsOfMeasure as uom on uom.Product = prod.Product
    inner join      I_InspectionResultValue    as res     on res.InspectionLot = ip.InspectionLot
    inner join      I_InspectionResult         as inspres on  inspres.InspectionLot               = res.InspectionLot
                                                          and inspres.InspPlanOperationInternalID = res.InspPlanOperationInternalID
                                                          and inspres.InspectionCharacteristic    = res.InspectionCharacteristic

    inner join      I_InspectionCharacteristic as char    on  char.InspectionLot               = res.InspectionLot
                                                          and char.InspPlanOperationInternalID = res.InspPlanOperationInternalID
                                                          and char.InspectionCharacteristic    = res.InspectionCharacteristic


    left outer join I_InspSubsetResult         as sub_res on  sub_res.InspectionLot               = res.InspectionLot
                                                          and sub_res.InspPlanOperationInternalID = res.InspPlanOperationInternalID
                                                          and sub_res.InspectionCharacteristic    = res.InspectionCharacteristic
                                                          /* ADDED THIS LINE TO STOP DUPLICATION: */
                                                          and sub_res.InspectionSubsetInternalID  = res.InspectionSubsetInternalID

    left outer join I_InspectionCodeText       as txt3   
                                                          on txt3.InspectionCatalog       = res.CharacteristicAttributeCatalog
                                                          and txt3.InspectionCodeGroup     = res.CharacteristicAttributeCodeGrp
                                                          and txt3.InspectionCode          = res.CharacteristicAttributeCode
                                                          and txt3.Language                = $session.system_language
                                                          
  
//
    left outer join I_InspectionSubset         as sub     on  sub.InspectionLot               = sub_res.InspectionLot
                                                          and sub.InspPlanOperationInternalID = sub_res.InspPlanOperationInternalID
                                                          and sub.InspectionSubsetInternalID  = sub_res.InspectionSubsetInternalID

    left outer join I_UnitOfMeasureText        as uom_txt on  uom_txt.UnitOfMeasure = char.InspectionSpecificationUnit
                                                          and uom_txt.Language      = $session.system_language

    left outer join I_Customer                 as cus     on cus.Customer = ip.SoldToParty

{

  key ip.Material,
  key ip.Batch,
  key res.InspectionLot,
  key char.InspectionCharacteristic,

      @EndUserText.label: 'Test Result Value'
      case
        when res.InspectionResultMeasuredValue is initial or res.InspectionResultMeasuredValue = 0
        then  txt3.InspectionCodeText
        else
          cast( fltp_to_dec( res.InspectionResultMeasuredValue as abap.dec(13,3) ) as abap.char(20) )
      end                                                         as TestResultValue,

     @EndUserText.label: 'Testing Parameters'
      char.InspectionCharacteristicText,

      ip.Plant,
      ip.InspectionLotText,
       res.InspectionResultItem,
       
        @EndUserText.label: 'Per Unit Weight'
      uom.QuantityDenominator,
       
         @EndUserText.label: 'Insp Name'
       res.InspRsltFreeDefinedTestEquip,

      /* Material Name */
      @EndUserText.label: 'Material Name'
      ip.InspectionLotObjectText,

      ip.InspectionLotType,
        @EndUserText.label: 'Storage Location'
      ip.InspectionLotStorageLocation,
      
       @EndUserText.label: 'Insp End Date'
      res.InspectionEndDate,
      
       @EndUserText.label: 'Insp End Time'
      res.InspectionEndTime,
      
       @EndUserText.label: 'Insp Start Date'
      res.InspectionStartDate,
      
       @EndUserText.label: 'Insp Start Time'
      res.InspectionStartTime,
      
       @EndUserText.label: 'Result'
      res.InspectionValuationResult,
      


      @EndUserText.label: 'Inspection Quantity'
      cast( ip.InspectionLotQuantity as abap.char(20) )           as InspectionQty,
      
  
      



      @EndUserText.label: 'Actual Lot Quantity'

      cast( ip.InspectionLotActualQuantity as abap.char(20) )     as ActualLotQty,
      
      @EndUserText.label: 'Defect / Rejected Quantity'

      cast( inspres.InspRsltNonconformingValsNmbr as abap.char(20) )     as DefectQty,
      
      @EndUserText.label: 'Good Quantity'
//         @Aggregation.default: #MAX
      cast( 
        cast( ip.InspectionLotActualQuantity as abap.dec(13,3) ) 
        - 
        cast( inspres.InspRsltNonconformingValsNmbr as abap.dec(13,3) ) 
        as abap.char(20)
      ) as GoodQty,
      
      ip.InspectionLotQuantityUnit                                as InspectionQuantityUnit,
      


      @EndUserText.label: 'Manufacturing Order'
      ip.ManufacturingOrder,

      @Semantics.businessDate.at: true
        @EndUserText.label: 'Start Dt'
      cast( ip.InspectionLotStartDate as abap.dats )              as InspectionLotStartDate,

      @Semantics.businessDate.at: true
        @EndUserText.label: 'End Dt'
      cast( ip.InspectionLotEndDate as abap.dats )                as InspectionLotEndDate,


      @Semantics.businessDate.at: true
        @EndUserText.label: 'Creation Date'
      cast( ip.InspectionLotCreatedOn as abap.dats )              as InspectionLotCreatedOn,


      @EndUserText.label: 'No. of Defects'
      @Aggregation.default: #MAX
      res.InspectionNumberOfDefects,

      @EndUserText.label: 'Defect Reason'
     txt3.InspectionCodeText as DefectReason,
       
      res.InspectionResultText,
      
      

      @EndUserText.label: ' Name'
      sub.InspectionSubsetLongCharKey                             as InspectorName,

      @Semantics.businessDate.at: true
        @EndUserText.label: 'SubSet Date'
      sub.InspectionSubsetDate,
  @EndUserText.label: 'Subset Time'
      sub.InspectionSubsetTime

}
where
  ip.InspectionLotType = '04'
  and ( prod.ProductGroup <> 'H138' and 
        prod.ProductGroup <> 'H140' and 
        prod.ProductGroup <> 'H149' and 
        prod.ProductGroup <> 'H151' )   
