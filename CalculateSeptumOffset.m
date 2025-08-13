function varargout = CalculateSeptumOffset(varargin)
% RegionCrop_unwrap_Redo: visualize grouped traces per unique BFim size

% Load IndTrack structure
IndTrack_path = 'C:\Users\TNest\Desktop\FtsW.mat';
data = load(IndTrack_path, 'IndTrack');
IndTrack = data.IndTrack;

% Initialize grouping variables
current_size = size(IndTrack(1).BFim);
current_index = 1;
group_indices = [];
PixelS = 100;

for jj = 1:length(IndTrack)
    ImBF = IndTrack(jj).BFim;
    this_size = size(ImBF);

    if isequal(this_size, current_size)
        group_indices = [group_indices, current_index];
    else
        %IndTrack = display_trace_group(IndTrack, group_indices, current_size, PixelS, 0.5);
        current_size = this_size;
        current_index = jj;
        group_indices = [group_indices, current_index];
    end
end

orig_group_indices = group_indices;
group_indices = unique(group_indices);

% Display final group
if ~isempty(group_indices)
    disp(group_indices)
    IndTrack = display_trace_group(IndTrack, orig_group_indices, group_indices, current_size, PixelS, 0.5);
    save(IndTrack_path, 'IndTrack');
end

% Save updated IndTrack structure
%save(IndTrack_path, 'IndTrack');
end

% === Helper Function ===
function IndTrack = display_trace_group(IndTrack, group_indices, indices, image_size, PixelS, ExpT)
    %clf; close all;
    %fig = figure('Units','normalized','Position',[0 0 1 1]); % Enlarged window
    %ImBF = double(IndTrack(indices(1)).BFim);
    %hImg = imshow(ImBF, [median(ImBF(:)), max(ImBF(:))]);
    %colormap(gca, gray); axis on; hold on;
    %uistack(hImg, 'bottom');

    i = 1;
    while i <= length(indices)

        clf; close all;
        fig = figure('Units','normalized','Position',[0 0 1 1]); % Enlarged window
        ImBF = double(IndTrack(indices(i)).BFim);
        hImg = imshow(ImBF, [median(ImBF(:)), max(ImBF(:))]);
        colormap(gca, gray); axis on; hold on;
        uistack(hImg, 'bottom');

        relevant_traces = find(group_indices == indices(i));

        %plot all traces that appear in this cell on top of it
        for j = 1:length(relevant_traces)

            Index = relevant_traces(j);
            Trace = IndTrack(Index).Trace;
    
            if isempty(Trace)
                i = i + 1;
                continue;
            end
    
            Time = Trace(:,1)*ExpT;
            TraceXY = Trace(:,2:3);  % in pixel
            Center = IndTrack(Index).Center;
    
            % Offset by cell center
            TraceXY(:,1) = TraceXY(:,1) + Center(1);
            TraceXY(:,2) = TraceXY(:,2) + Center(2);
    
            % === Plot trajectory ===
            title(sprintf('Trace %d: Click LEFT & RIGHT, then TOP & BOTTOM of cell', Index));
            RangeX = IndTrack(Index).RangeX;
            disp(RangeX)
            try
                xline(RangeX(1),'-r');
                xline(RangeX(2),'-r');
            catch
            end
            colorCodeTracePlot(Time, TraceXY, 0.8);
        end

        % === LEFT & RIGHT clicks ===
        disp('Click LEFT and RIGHT sides of the cell (or press Enter to skip)');
        [x_lr, y_lr] = ginput(2);
        if length(x_lr) < 2
            warning('Fewer than 2 clicks detected. Skipping this trace.');
            i = i + 1;
            continue;
        end
        x_left = min(x_lr);
        x_right = max(x_lr);
        y_min = min(y_lr);
        y_max = max(y_lr);

        try
            xline(x_left, 'b--', 'Left');
            xline(x_right, 'b--', 'Right');
            plot(x_lr, y_lr, 'g', 'LineWidth', 2);
        catch ME
            warning('Could not plot xlines: %s', ME.message);
        end

        % === Septum geometry ===
        SeptalD = x_right - x_left;
        SRadius = SeptalD / 2 + 35 / PixelS;
        center_x = x_right + SeptalD / 2;
        center_y = y_min + (y_max - y_min) / 2;

        % === TOP & BOTTOM clicks ===
        disp('Click TOP and BOTTOM of the cell (or press Enter to skip)');
        [x_tb, y_tb] = ginput(2);
        if length(y_tb) < 2
            warning('Fewer than 2 clicks detected for TOP/BOTTOM. Skipping this trace.');
            i = i + 1;
            continue;
        end

        try
            plot(x_tb, y_tb, 'r--', 'LineWidth', 2);
        catch ME
            warning('Could not plot vertical line: %s', ME.message);
        end

        % === ANGLE OFFSET ===
        vec1 = [x_tb(2) - x_tb(1), y_tb(2) - y_tb(1)];
        vec2 = [x_lr(2) - x_lr(1), y_lr(2) - y_lr(1)];
        dot_product = dot(vec1, vec2);
        mag1 = norm(vec1);
        mag2 = norm(vec2);
        cos_theta = dot_product / (mag1 * mag2);
        cos_theta = max(min(cos_theta, 1), -1);  % Clamp
        offset_angle = acosd(cos_theta); % degrees

        for j = 1:length(relevant_traces)
            Index = relevant_traces(j);
            IndTrack(Index).RangeX = [x_left, x_right];
            IndTrack(Index).RecenteredCenter = [center_x, center_y];
            IndTrack(Index).LongAxisPoints = [x_tb(:), y_tb(:)];
            IndTrack(Index).AngleOffsetFromSeptum = offset_angle;
        end

        % === OUTPUT ===
        OutputS = {
            ['Cell centered at X = ' num2str(center_x, '%.2f') ' pixel']
            ['Septum radius = ' num2str(SRadius, '%.2f') ' pixel']
            ['Septum radius = ' num2str(SRadius * PixelS, '%.1f') ' nm']
            ['Septal distance = ' num2str(SeptalD, '%.2f') ' pixel']
            ['Trajectory offset angle = ' num2str(offset_angle, '%.2f') '°']
        };

        fprintf('--- Trace %d Summary ---\n', Index);
        for k = 1:numel(OutputS)
            disp(OutputS{k});
        end

        % === Wait for 'a' or 'd' to move ===
        disp('Press ''a'' to go back, ''d'' to go forward');
        waitforbuttonpress;
        key = get(gcf, 'CurrentCharacter');
        if strcmpi(key, 'a')
            i = max(i - 1, 1);
        elseif strcmpi(key, 'd')
            i = i + 1;
        else
            i = i + 1; % default is forward
        end
    end

    title(sprintf('Group with BFim size [%d %d], %d traces', image_size, length(indices)));
    close(gcf);
end

