using Tempest.Application.Common.Interfaces;
using Tempest.Application.Common.Messaging;
using Tempest.Application.Common.Results;
using Tempest.Domain.Entities;

namespace Tempest.Application.Settings.Commands;

public sealed record UpdateSiteIconCommand(byte[]? Content) : ICommand
{
    public const int MaxBytes = 256 * 1024;
}

internal sealed class UpdateSiteIconCommandHandler(IStoreSettingsRepository repository, IUnitOfWork unitOfWork)
    : ICommandHandler<UpdateSiteIconCommand>
{
    public async Task<Result> Handle(UpdateSiteIconCommand request, CancellationToken cancellationToken)
    {
        if (request.Content is { Length: > UpdateSiteIconCommand.MaxBytes })
        {
            return Error.Validation(nameof(request.Content), "El icono supera el máximo de 256 KB.");
        }

        if (request.Content is not null && SiteIconDto.FromContent(request.Content) is null)
        {
            return Error.Validation(nameof(request.Content), "Selecciona una imagen PNG o ICO válida.");
        }

        var settings = await repository.GetAsync(cancellationToken);
        if (settings is null)
        {
            settings = StoreSettings.CreateDefault();
            repository.Add(settings);
        }

        settings.SetSiteIcon(request.Content);
        await unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }
}
