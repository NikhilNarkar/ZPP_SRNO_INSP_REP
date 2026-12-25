@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'SRNO - Defect Reason Value Help'
@ObjectModel.resultSet.sizeCategory: #XS
define view entity ZI_SRN_DEFECT_VH
  as select distinct from ZI_SRN_INSP_RAW
{
  key DefectReason
}
where DefectReason    <> ''
  and ValuationResult =  'R'
