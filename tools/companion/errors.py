"""The Companion's errors. The text of each is shown to the user as it is:
one or two plain sentences in the language in use."""


class CompanionError(Exception):
    """Something the user has to know; str() is the text."""


class Cancelled(CompanionError):
    """The user stopped the work, or answered no to a question."""


class NeedPassword(CompanionError):
    """The Ultimate has a network password, and none or a wrong one was sent."""


class NotReachable(CompanionError):
    """No connection to the Ultimate, or it broke."""


class Refused(CompanionError):
    """The Ultimate answered, but did not do it (no such file, disk full ...)."""


class GeosRunning(CompanionError):
    """GeoUltra runs: nothing may be written to the stick."""


class BadArchive(CompanionError):
    """Not a release archive of GeoUltra, or a damaged one."""


class DownloadError(CompanionError):
    """GitHub not reachable, or its answer not as expected."""
