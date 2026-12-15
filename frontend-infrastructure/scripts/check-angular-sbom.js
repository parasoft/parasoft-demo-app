const { readFileSync } = require('node:fs');
const { packages } = require('../package-lock.json');

const [, , sbomPath] = process.argv;

try {
  if (!sbomPath) throw new Error('Provide the path to a CycloneDX JSON SBOM.');

  const { components = [] } = JSON.parse(readFileSync(sbomPath, 'utf8'));
  const { version } = packages['node_modules/angular'];
  const expected = `pkg:npm/angular@${version}`;
  // A merged SBOM can include a second inventory entry inferred from the WAR.
  const angular = components.filter(({ group, name, purl }) =>
    (!group && name === 'angular') || /^pkg:npm\/angular(?:[@?#]|$)/.test(purl)
  );
  const [core] = angular;
  const purl = core?.purl ? decodeURIComponent(core.purl.split(/[?#]/, 1)[0]) : '';
  if (angular.length !== 1 || purl !== expected || core.version !== version) {
    const found = angular.map(component => component.purl || `${component.name}@${component.version}`);
    throw new Error(`Expected exactly one ${expected} component in ${sbomPath}. Found ${found.join(', ') || 'none'}.`);
  }
  console.log(`Verified ${expected} in ${sbomPath}.`);
} catch (error) {
  console.error(`AngularJS SBOM check failed: ${error.message}`);
  process.exitCode = 1;
}
