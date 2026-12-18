/**CFile****************************************************************

  FileName    [pdr2Stub.c]

  SystemName  [ABC: Logic synthesis and verification system.]

  PackageName [Property directed reachability, second implementation.]

  Synopsis    [Stand-ins for the PDR2 engine, which is removed.]

  Author      [Silimate]

  Affiliation [Silimate]

  Date        [Dec 2026]

  Revision    []

***********************************************************************/

#include "pdr2.h"

ABC_NAMESPACE_IMPL_START

////////////////////////////////////////////////////////////////////////
///                     FUNCTION DEFINITIONS                         ///
////////////////////////////////////////////////////////////////////////

// Silimate: PDR2 is built on GipSAT (src/proof/pdr/gipsat), which is removed, as it derives
// from GPL-3.0 code. Its callers stay unchanged and see every run end undecided (-1).

void Pdr2_ManSetDefaultParams( Pdr2_Par_t * pPars )
{
    memset( pPars, 0, sizeof(Pdr2_Par_t) );
}
int Pdr2_ManSolveGia( struct Gia_Man_t_ * pGia, Pdr2_Par_t * pPars )
{
    return -1;
}
int Pdr2_ManSolve( Aig_Man_t * p, Pdr2_Par_t * pPars )
{
    return -1;
}
int Pdr2_ManSolveAbstraction( Aig_Man_t * p, Pdr2_Par_t * pPars )
{
    return -1;
}
int Pdr2_ManSolveInit( Aig_Man_t * p, Vec_Int_t * vInit, Pdr2_Par_t * pPars )
{
    return -1;
}
int Pdr2_ManSolveHints( Aig_Man_t * pAig, Vec_Wec_t * vCubes, abctime TimeStop,
    int (*pFuncStop)(int), int * piFrame, int fVerbose )
{
    return -1;
}
int Pdr2_ManSolveFrameHints( Aig_Man_t * pAig, Vec_Wec_t * vCubes, abctime TimeStop,
    int (*pFuncStop)(int), int * piFrame, int fVerbose, Pdr2_FrameHintFunc pFuncFrame, void * pFrameData )
{
    return -1;
}
int Pdr2_FrameIsStopped( const Pdr2_Frame_t * pFrame )
{
    return 1;
}
int Pdr2_FrameReadCube( const Pdr2_Frame_t * pFrame, int iLevel, int iCube, const int ** ppLits )
{
    *ppLits = NULL;
    return -1;
}
int Pdr2_FrameBlockCube( const Pdr2_Frame_t * pFrame, int iLevel, Vec_Int_t * vCube,
    int nConfLimit, abctime TimeStop, int * pfClosed )
{
    *pfClosed = 0;
    return 0;
}
int Pdr2_ManBurstBmc( struct Gia_Man_t_ * p, abctime TimeStop, int (*pFuncStop)(int) )
{
    return -1;
}

////////////////////////////////////////////////////////////////////////
///                       END OF FILE                                ///
////////////////////////////////////////////////////////////////////////

ABC_NAMESPACE_IMPL_END
