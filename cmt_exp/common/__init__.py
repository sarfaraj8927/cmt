"""Code shared by the CUDA and the IQM experiment stacks.

Submodules are imported explicitly (``from cmt_exp.common import designs``) so that running a
module with ``python -m cmt_exp.common.designs`` does not import it twice.

``designs``
    the topology families both stacks run, and the design-set file that ties them together;
``io``
    provenance-stamped result files;
``statistics``
    variance estimators with the shot/trajectory noise floor subtracted.
"""

__all__ = ["designs", "io", "statistics"]
