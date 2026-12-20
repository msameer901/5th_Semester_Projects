function [frequencyAxis,magnitude] = calculateSpectrum(x,fs)
% CALCULATESPECTRUM
% Calculates the single-sided FFT magnitude spectrum.

x = x(:);

N = length(x);

% Avoid division by zero.
if N < 2
    frequencyAxis = 0;
    magnitude = 0;
    return;
end

% Remove DC component.
x = x-mean(x);

% Hann window.
window = 0.5-0.5*cos( ...
    2*pi*(0:N-1)'/(N-1));

xw = x.*window;

% FFT.
X = fft(xw);

% Positive-frequency components.
halfN = floor(N/2)+1;

magnitude = abs(X(1:halfN))/sum(window);

% Convert to single-sided magnitude.
if length(magnitude) > 2
    magnitude(2:end-1) = 2*magnitude(2:end-1);
end

% Frequency axis.
frequencyAxis = (0:halfN-1)'*(fs/N);

end