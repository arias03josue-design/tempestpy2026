using Tempest.Application.Common.Interfaces;
using Tempest.Application.Common.Messaging;
using Tempest.Application.Common.Results;
using Tempest.Application.Common.Security;

namespace Tempest.Application.Settings.Queries;

public sealed record GetSiteIconQuery : IQuery<SiteIconDto?>, IAllowAnonymous;

public sealed record GetSiteIconVersionQuery : IQuery<Guid?>, IAllowAnonymous;

internal sealed class GetSiteIconQueryHandler(IStoreSettingsRepository settings)
    : IQueryHandler<GetSiteIconQuery, SiteIconDto?>
{
    public async Task<Result<SiteIconDto?>> Handle(GetSiteIconQuery request, CancellationToken cancellationToken)
    {
        var current = await settings.GetAsync(cancellationToken);
        return Result.Success(SiteIconDto.FromContent(current?.SiteIcon));
    }
}

internal sealed class GetSiteIconVersionQueryHandler(IStoreSettingsRepository settings)
    : IQueryHandler<GetSiteIconVersionQuery, Guid?>
{
    public async Task<Result<Guid?>> Handle(GetSiteIconVersionQuery request, CancellationToken cancellationToken) =>
        Result.Success(await settings.GetSiteIconVersionAsync(cancellationToken));
}
